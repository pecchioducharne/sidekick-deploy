# Sidekick on Kubernetes

One Helm chart runs Sidekick on any conformant cluster, on any cloud or on premises.
The chart is `deploy/helm/sidekick/`, and its values are documented in `deploy/cloud/README.md`.
Prompts, documents and the open-weight model stay in your cluster.

## Install

The image is licensed.
Create the pull secret from the license token in your Drafted welcome email, then install the public chart.

```sh
kubectl create namespace sidekick
read -rsp 'License token: ' T
kubectl -n sidekick create secret docker-registry sidekick-license \
  --docker-server=us-central1-docker.pkg.dev --docker-username=_json_key_base64 --docker-password="$T"; unset T
helm install sidekick oci://us-central1-docker.pkg.dev/drafted-sovereign/sidekick-charts/sidekick --version 0.1.0-rc1 \
  --namespace sidekick \
  --set 'imagePullSecrets[0].name=sidekick-license' \
  --set publicHost=sidekick.example.com \
  --set image.digest=sha256:f3029581983d04a4fb3cc7fdd6b4f58fd231c765028636baafc7d44b85742418 \
  --set ingress.className=<class> \
  --set ingress.certManager.createIssuer=true --set ingress.certManager.acmeEmail=you@example.com
```

`publicHost` is required.
Use your own issuer with `ingress.certManager.issuer=<name>`, or put a certificate in `ingress.tls.secretName`.
Add `--set model.runtime=vllm` on a node with an NVIDIA GPU.
The image reference above is the current tested one from `deploy/cloud/release.json`.
The chart's default `image.repository` is the licensed registry. Set it to host the image yourself.

## Get the pairing link

```sh
kubectl -n sidekick get pods -w          # wait until every pod is Ready
kubectl -n sidekick exec deploy/sidekick -- sidekick pairing-url
```

The link is `https://<host>/know#pair=<key>`.
Anyone who has it can pair a browser, so treat it as owner only.

## Remove it

```sh
helm uninstall sidekick --namespace sidekick
kubectl delete namespace sidekick
```

Helm keeps the state claim and the database secret on uninstall.
Deleting the namespace removes them and the data.

## Cluster notes

| Cluster | What to know |
| --- | --- |
| Amazon EKS | Needs the EBS CSI driver for volumes. For GPUs use a `g6` node group with the NVIDIA device plugin. Use the AWS Load Balancer Controller or any ingress class. |
| Google GKE | The default `standard-rwo` storage class works. For GPUs add an `nvidia-l4` node pool. Autopilot works for CPU. |
| Azure AKS | The default managed disk class works. For GPUs add an `NC4as_T4_v3` node pool with the GPU driver enabled. |
| Alibaba ACK | Use an ESSD storage class. For GPUs use a `gn7i` node pool. |
| k3s or RKE2 on premises | Bundled local-path storage works on one node. Use the bundled Traefik or ingress-nginx with cert-manager, or your own certificate. For GPUs install the NVIDIA container toolkit and device plugin. Set `openshift=true` on OpenShift. |

## Optional: SkyPilot

To skip cluster management, `deploy/skypilot/sidekick.yaml` starts the same stack on the cheapest available machine.
