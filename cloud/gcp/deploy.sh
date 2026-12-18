#!/bin/sh
# Start Sidekick on one Compute Engine VM in your own project, wait until it is ready, and print the
# one-time pairing link. Run it in Cloud Shell or anywhere gcloud is signed in.
#
#   sh deploy.sh              create (or reuse) the VM, firewall rule and address
#   sh deploy.sh --teardown   delete everything this script created
#
# Settings (environment): PROJECT, REGION, ZONE, SIDEKICK_NAME, SIDEKICK_GPU=1, SIDEKICK_MODEL_PROFILE,
# SIDEKICK_MODEL_RUNTIME, SIDEKICK_PUBLIC_HOST, SIDEKICK_ACME_EMAIL, SIDEKICK_IMAGE (digest pinned),
# SIDEKICK_REGISTRY_TOKEN (the license token from your Drafted welcome email, asked for if not set),
# SIDEKICK_REGISTRY_USER,
# DISK_GB, ALLOWED_CIDR, EXTRA_LABELS (comma separated key=value), WAIT_MINUTES.
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
PROJECT=${PROJECT:-$(gcloud config get-value project 2>/dev/null)}
REGION=${REGION:-us-central1}
ZONE=${ZONE:-${REGION}-a}
NAME=${SIDEKICK_NAME:-sidekick}
MODEL=${SIDEKICK_MODEL_PROFILE:-qwen-3-5-4b}
IMAGE=${SIDEKICK_IMAGE:-$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['image'])" "$HERE/../release.json")}
DISK_GB=${DISK_GB:-200}
ALLOWED_CIDR=${ALLOWED_CIDR:-0.0.0.0/0}
WAIT_MINUTES=${WAIT_MINUTES:-45}
LABELS="sidekick=true${EXTRA_LABELS:+,$EXTRA_LABELS}"

[ -n "$PROJECT" ] || { echo "No project. Run: gcloud config set project YOUR_PROJECT_ID" >&2; exit 2; }
case "$NAME" in *[!a-z0-9-]*|"") echo "SIDEKICK_NAME must be lowercase letters, digits and dashes." >&2; exit 2;; esac
G="gcloud --project=$PROJECT --quiet"

teardown() {
  echo "Deleting Sidekick resources named $NAME in $PROJECT ..."
  $G compute instances delete "$NAME" --zone="$ZONE" --delete-disks=all 2>/dev/null || true
  $G compute firewall-rules delete "$NAME-web" 2>/dev/null || true
  $G compute addresses delete "$NAME-ip" --region="$REGION" 2>/dev/null || true
  echo "Done."
}
[ "${1:-}" = "--teardown" ] && { teardown; exit 0; }

if [ "${SIDEKICK_GPU:-0}" = "1" ]; then
  MACHINE=g2-standard-4; GPU_FLAGS="--maintenance-policy=TERMINATE"
else
  MACHINE=${MACHINE:-e2-standard-8}; GPU_FLAGS=""
fi

echo "Project $PROJECT, zone $ZONE, machine $MACHINE, model $MODEL"
$G services enable compute.googleapis.com >/dev/null

# The licensed image is private. Ask for the token without echoing it.
if [ -z "${SIDEKICK_REGISTRY_TOKEN:-}" ] && [ -t 0 ]; then
  printf 'Paste the license token from your Drafted welcome email (hidden, press Enter): ' >&2
  stty -echo 2>/dev/null || true; read -r SIDEKICK_REGISTRY_TOKEN || true; stty echo 2>/dev/null || true; echo >&2
fi
if [ -z "${SIDEKICK_REGISTRY_TOKEN:-}" ]; then
  echo "No license token. Without one the VM can only pull an image you host in your own project." >&2
fi

USERDATA=$(mktemp)
trap 'rm -f "$USERDATA"' EXIT
# D1's renderer fills the one universal bootstrap and refuses an image that is not pinned by digest.
SIDEKICK_IMAGE="$IMAGE" SIDEKICK_MODEL_PROFILE="$MODEL" SIDEKICK_MODEL_RUNTIME="${SIDEKICK_MODEL_RUNTIME:-auto}" \
  SIDEKICK_PUBLIC_HOST="${SIDEKICK_PUBLIC_HOST:-}" SIDEKICK_ACME_EMAIL="${SIDEKICK_ACME_EMAIL:-}" \
  SIDEKICK_REGISTRY_TOKEN="${SIDEKICK_REGISTRY_TOKEN:-}" SIDEKICK_REGISTRY_USER="${SIDEKICK_REGISTRY_USER:-}" \
  python3 "$HERE/../bootstrap/render.py" --output "$USERDATA"

$G compute addresses describe "$NAME-ip" --region="$REGION" >/dev/null 2>&1 ||
  $G compute addresses create "$NAME-ip" --region="$REGION" >/dev/null
ADDRESS=$($G compute addresses describe "$NAME-ip" --region="$REGION" --format='value(address)')

$G compute firewall-rules describe "$NAME-web" >/dev/null 2>&1 ||
  $G compute firewall-rules create "$NAME-web" --network=default --direction=INGRESS --action=ALLOW \
    --rules=tcp:443,tcp:80 --source-ranges="$ALLOWED_CIDR" --target-tags="$NAME" >/dev/null

if ! $G compute instances describe "$NAME" --zone="$ZONE" >/dev/null 2>&1; then
  # shellcheck disable=SC2086
  $G compute instances create "$NAME" --zone="$ZONE" --machine-type="$MACHINE" $GPU_FLAGS \
    --image-family=ubuntu-2404-lts-amd64 --image-project=ubuntu-os-cloud \
    --boot-disk-size="${DISK_GB}GB" --boot-disk-type=pd-balanced \
    --address="$ADDRESS" --tags="$NAME" --labels="$LABELS" \
    --scopes=cloud-platform --metadata=enable-guest-attributes=TRUE,block-project-ssh-keys=TRUE \
    --metadata-from-file=user-data="$USERDATA" >/dev/null
fi

echo "Waiting for Sidekick to report ready (the model downloads first, up to $WAIT_MINUTES minutes) ..."
tries=$((WAIT_MINUTES * 6)); state=
while [ "$tries" -gt 0 ]; do
  state=$($G compute instances get-guest-attributes "$NAME" --zone="$ZONE" --query-path=sidekick/state --format='value(value)' 2>/dev/null || true)
  case "$state" in ready|failed) break ;; esac
  tries=$((tries - 1)); sleep 10
done
if [ "${state:-}" != "ready" ]; then
  echo "Sidekick did not become ready (state: ${state:-none}). Check: gcloud compute instances get-serial-port-output $NAME --zone=$ZONE --project=$PROJECT" >&2
  echo "Remove everything with: sh $0 --teardown" >&2
  exit 1
fi

# The bootstrap prints the one-time pairing link once on the serial console, between BEGIN and END markers. Read it back, never log it.
PAIRING=$($G compute instances get-serial-port-output "$NAME" --zone="$ZONE" 2>/dev/null \
  | awk '/PAIRING URL BEGIN/{f=1;next} /PAIRING URL END/{f=0} f' | grep -o 'https://[^ ]*#pair=[^ ]*' | tail -1 || true)
URL=$($G compute instances get-guest-attributes "$NAME" --zone="$ZONE" --query-path=sidekick/url --format='value(value)' 2>/dev/null || true)
[ -n "$URL" ] || URL="https://${SIDEKICK_PUBLIC_HOST:-$ADDRESS}"
# The token rode in the instance metadata. The bootstrap has used and blanked it, so drop the copy.
[ -n "${SIDEKICK_REGISTRY_TOKEN:-}" ] && $G compute instances remove-metadata "$NAME" --zone="$ZONE" --keys=user-data >/dev/null 2>&1 || true
echo
echo "Sidekick is ready at $URL"
[ -n "${SIDEKICK_PUBLIC_HOST:-}" ] && echo "Point $SIDEKICK_PUBLIC_HOST at $ADDRESS if you have not yet."
if [ -n "$PAIRING" ]; then echo "Open this one-time pairing link: $PAIRING"; else echo "Pairing link not on the console. Run: gcloud compute ssh $NAME --zone=$ZONE --tunnel-through-iap --command 'sudo sidekick-ctl pairing-url'"; fi
echo "Remove everything later with: sh $0 --teardown"
