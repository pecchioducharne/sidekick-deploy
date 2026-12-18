# Run Sidekick on your Google Cloud

## Start

This sets up one machine in your own project.
Your prompts, documents and the open-weight model stay on it.
Nothing is sent to Drafted.

Pick the project to use:

```sh
gcloud config set project YOUR_PROJECT_ID
```

Click **Next**.

## Choose a size

The default is a CPU machine running the recommended model, the cheapest setup that works.
Add `SIDEKICK_GPU=1` for an NVIDIA L4 GPU.
Set `REGION` to move it closer to your people.
Set `SIDEKICK_PUBLIC_HOST` to a DNS name you control for a trusted certificate.

## Have your license token ready

The Sidekick image is licensed.
Your Drafted welcome email has a license token.
The script asks for it and hides what you paste.
It is read-only and limited to the Sidekick image.

## Create it

```sh
sh cloud/gcp/deploy.sh
```

The script opens ports 443 and 80, starts the machine, and waits until Sidekick reports ready.
The first start downloads the model, so allow about ten minutes.
When it finishes it prints a one-time pairing link.
Open that link to connect your browser.

## Remove it

When you are done:

```sh
sh cloud/gcp/deploy.sh --teardown
```

This deletes the machine, its disk, its address and the firewall rule.
