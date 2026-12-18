# Sidekick deploy

Launchers for running Drafted Sidekick in your own cloud account.
Prompts, documents and the open-weight model stay on the machine you create.
Nothing is sent to Drafted.

This repository holds only the deploy files.
The Sidekick image is licensed and private.
Your Drafted welcome email contains a license token that lets your account pull it.
Every launcher asks for the token in a hidden field.

| Cloud | Start |
| --- | --- |
| Google Cloud | Open in Cloud Shell: `https://shell.cloud.google.com/?cloudshell_git_repo=https://github.com/pecchioducharne/sidekick-deploy&cloudshell_tutorial=cloud/gcp/tutorial.md` |
| Microsoft Azure | `cloud/azure/azuredeploy.json`, deployed from the portal custom template page or `az deployment group create --template-uri` |
| Alibaba Cloud | `cloud/alibaba/sidekick.ros.yaml`, created from the ROS console or `aliyun ros CreateStack --TemplateURL` |
| Amazon Web Services | `cloud/aws/sidekick.yaml`, uploaded to CloudFormation |
| Kubernetes | `helm install sidekick oci://us-central1-docker.pkg.dev/drafted-sovereign/sidekick-charts/sidekick` |
| SkyPilot | `skypilot/sidekick.yaml` |

The in-app screen "Run on your cloud" builds the exact links and commands for your settings.

## Layout

- `cloud/` templates, the one bootstrap (`cloud/bootstrap/cloud-init.yaml`), the Cloud Shell tutorial and script, and `cloud/release.json`, which pins the image by digest
- `helm/sidekick/` the Helm chart
- `container/` the Compose file and model table the bootstrap uses
- `skypilot/` an optional SkyPilot task

Each tag (for example `v0.1.0-rc1`) is one release.
Templates embed the image digest of that release and refuse tags.

## License

Apache-2.0, for the files in this repository only.
It does not cover the Sidekick image or anything inside it, which is licensed separately by Drafted.
Apache-2.0 lets customers and cloud marketplaces adapt the templates, and its patent grant makes that safe.
The files hold no product code.
