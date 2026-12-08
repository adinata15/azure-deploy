# Azure hello stack on free credit

Credit-safe Azure reference stack with Terraform and GitHub Actions OIDC.

- Azure Blob Storage static website — **object storage** (S3-style frontend)
- Azure Functions Flex Consumption — **serverless compute**
- Azure API Management Consumption — **API gateway**
- Azure Standard Load Balancer + Ubuntu VM (Azure counterpart of ELB + EC2) — **regional load balancer and virtual machine** — **all stages**
- Azure Front Door Standard — **CDN** + global load balancer — **all stages** (Free Trial subscriptions cannot create it)
- Azure platform DNS — **DNS** (default `*.azurefd.net`, `*.azure-api.net`, `*.azurewebsites.net`, `*.web.core.windows.net` hostnames)
- Microsoft Entra ID with GitHub OIDC — **identity and access management (IAM)**
- Azure role assignments (RBAC) — **authorization**

Three stages on one subscription: **dev**, **uat**, and **prod**. Each stage has its own resource group, Terraform state file, deploy identity, and GitHub environment. Front Door is on in every stage, so each stage pays its own Standard base fee. Azure rejects Front Door on Free Trial and Student subscriptions.

Azure default hostnames only. No custom DNS zone or Application Gateway. Each stage has one VNet that holds the VM; the load balancer frontend is a public IP address.

## Load balancer and VM

Every stage runs one Standard public Load Balancer and one small Ubuntu 24.04 VM (`infra/loadbalancer.tf`, `infra/cloud-init.yaml`). The size and region come from the stage tfvars (see below).

- The balancer forwards TCP 80 to the VM and probes `http://<vm>:80/`.
- The VM has no public IP. An outbound rule on the balancer gives it internet access.
- Cloud-init starts a small Python HTTP server (systemd unit `hello.service`) that returns `hello from virtual machine`.
- One backend means the balancer checks health and forwards traffic. It does not split traffic across machines.
- The URL is HTTP only. A regional load balancer does not terminate TLS.
- Azure requires an admin credential, so Terraform generates an RSA key (`tls_private_key`). It is never output and lives only in the Terraform state. The NSG has no SSH rule, so nothing can log in over the network.
- The free subscription cannot create any small VM size in `southeastasia` (every size reports `NotAvailableForSubscription`), and each region has a 4 vCPU quota. The VM, load balancer, and network therefore use `vm_location` and `vm_size` from the stage tfvars: `dev` and `uat` use `eastasia` with `Standard_B2ats_v2`, and `prod` uses `koreacentral` with `Standard_B2ts_v2`. The resource groups stay in `southeastasia`. Check availability with `az vm list-skus --location <region> --resource-type virtualMachines --all` before you change either value.

## Access control

Blob Storage, Functions, API Management, and Front Door use public Azure endpoints with no NSG, because an NSG attaches only to a subnet or network interface. The VM network interface has an NSG.

| Layer | Azure control | Setting in this repo |
| --- | --- | --- |
| Security group (NSG) | `azurerm_network_security_group` | On the VM network interface only: TCP 80 from `Internet` and from `AzureLoadBalancer`. No SSH rule. |
| Network ACL (storage firewall) | `network_rules` on each storage account | `default_action = "Allow"`, `bypass = ["AzureServices"]`, `public_network_access = "Enabled"` on the web, function, and Terraform state accounts |
| Container ACL | `container_access_type` | `private` on `function-releases` and `tfstate`; `allow_nested_items_to_be_public = false` on every account, so the blob API has no anonymous read |
| Public read path | Static website endpoint | `https://<web>.web.core.windows.net/` only |
| Authentication | Managed identity + Entra ID | Function package storage uses `Storage Blob Data Owner` for the function identity; state storage has shared keys off |
| Transport | TLS | `min_tls_version = "TLS1_2"`, HTTPS only |

Why the storage network ACL stays on Allow: the firewall applies to the static website endpoint, Front Door Standard cannot reach storage through Private Link, and GitHub-hosted runners use dynamic IPs. A `Deny` default would break the public page, the CDN origin, and CI.

The function endpoints and the API Management gateway are anonymous on purpose so the curl checks work (`authLevel = "anonymous"`, `subscription_required = false`).

## Diagrams

- [Runtime architecture](docs/azure-hello-architecture.html) — request path and hello replies
- [Deploy path](docs/azure-hello-deploy.html) — bootstrap, OIDC, plan, apply, smoke
- [Reviewer endpoint checks](docs/reviewer-endpoints.md) — curl each hop on every stage, with live URLs

Regenerate from specs:

```bash
node ~/.claude/skills/archify/bin/archify.mjs deliver architecture docs/archify/architecture.json docs/azure-hello-architecture.html --quality showcase
node ~/.claude/skills/archify/bin/archify.mjs deliver workflow docs/archify/deploy.json docs/azure-hello-deploy.html --quality showcase
```

## Stages

| Stage | Azure resource group | GitHub environment | Branch | Front Door |
| --- | --- | --- | --- | --- |
| dev | `rg-azure-hello-dev` | `dev` | `dev` | yes |
| uat | `rg-azure-hello-uat` | `uat` | `staging` | yes |
| prod | `rg-azure-hello-prod` | `prod` | `master` | yes |

Promotion flow:

1. Merge into `dev` → apply **dev**
2. Merge `dev` into `staging` → apply **uat**
3. Merge `staging` into `master` → apply **prod** (waits for a GitHub environment reviewer)

Pull requests into those branches run **plan only** for the matching stage.

## What each URL returns

| URL | Body | Stages |
| --- | --- | --- |
| `https://<func>.azurewebsites.net/api/function` | `hello from function` | all |
| `https://<func>.azurewebsites.net/api/health` | `ok` | all |
| `https://<apim>.azure-api.net/hello` | `hello from api gateway` | all |
| `https://<apim>.azure-api.net/function` | `hello from function` | all |
| `https://<web>.web.core.windows.net/` | page text `hello from blob storage` | all |
| `http://<lb-public-ip>/` | `hello from virtual machine` | all |
| `https://<endpoint>.azurefd.net/` | same page, cached, `X-Served-By: azure-front-door` | all |
| `https://<endpoint>.azurefd.net/cdn` | `hello from cdn` | all |
| `https://<endpoint>.azurefd.net/gateway` | `hello from api gateway` | all |
| `https://<endpoint>.azurefd.net/function` | `hello from function` | all |

Terraform prints every URL in `infra` outputs after apply. The apply job curls only the origin URLs (function, health, API Management, static website, load balancer) and retries for several minutes for VM boot and function cold start. It does not wait on Front Door; edge routes can take longer than a CI job to propagate. Curl the Front Door URLs manually after apply when you need to check the CDN.

## Free credit guide

1. Create an [Azure free account](https://azure.microsoft.com/free/) and copy the subscription id. Confirm the current **$200 / 30 days** credit and always-free quotas in the portal before you apply.
2. Expect, on every stage, the **Standard Load Balancer, its static public IP, and the small VM with its OS disk** to be the main draw on that credit. They bill while they exist, even at zero traffic. Storage, Functions Flex Consumption, and API Management Consumption stay near zero at hello-world volume. Check current pricing before you leave the stack running.
3. Do not convert the subscription to uncapped pay-as-you-go until you intend to keep the stack.
4. Destroy the stages the same day if the goal is to keep the credit. Front Door keeps billing until Azure finishes deleting it. Every stage also runs the load balancer and VM.

Left out on purpose (they burn credit fast): Application Gateway, Front Door Premium, API Management Developer/Standard, Log Analytics, second region.

## Prerequisites

- Azure CLI (`az`)
- Terraform `>= 1.6`
- Node.js 22+ and npm (TypeScript Function App build)
- A GitHub repository for this project
- GitHub CLI (`gh`) for the environment setup script
- `az login` as a subscription owner for the one-time bootstrap

## 1. Bootstrap (once, on your machine)

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars
# set github_org and github_repo
az login
az account set --subscription "<subscription-id>"
terraform init
terraform apply
terraform output
```

Bootstrap creates:

- App resource groups `rg-azure-hello-dev`, `rg-azure-hello-uat`, `rg-azure-hello-prod`
- `rg-azure-hello-tfstate` with a versioned state storage account and container `tfstate`
- Deploy identities `id-azurehello-gha-dev|uat|prod` with federated credentials for `repo:ORG@OWNER_ID/REPO@REPO_ID:environment:dev|uat|prod`
- Plan identity `id-azurehello-gha-plan` with a federated credential for `repo:ORG@OWNER_ID/REPO@REPO_ID:pull_request`
- Role assignments: each deploy identity is **Contributor** and **Storage Blob Data Contributor** on its app resource group, plus **Role Based Access Control Administrator** on that group limited by a condition to creating and deleting **Storage Blob Data Owner** assignments (the Function App identity needs one on its package account), and **Storage Blob Data Contributor** on the state account; the plan identity is **Reader**, **Storage Account Key Operator Service Role**, **Storage Blob Data Reader**, and a custom read-only role (`azurehello-plan-site-config-reader`, one action: `Microsoft.Web/sites/config/list/action`) on the three app resource groups, and **Storage Blob Data Reader** on the state account

Bootstrap state stays local and is gitignored. CI cannot delete the state account or the identities.

## 2. GitHub branches, environments, and OIDC

Create long-lived branches from `master`:

```bash
git branch dev master
git branch staging master
git push -u origin dev
git push -u origin staging
```

After bootstrap, wire secrets and environments:

```bash
chmod +x scripts/setup-github-environments.sh
./scripts/setup-github-environments.sh
# or: ./scripts/setup-github-environments.sh OWNER/REPO
```

The script creates GitHub environments **`dev`**, **`uat`**, and **`prod`**, limits each to its branch (`dev`, `staging`, `master`), adds the logged-in user as a required reviewer on **prod** (self-approval allowed), and writes:

| Location | Name | Bootstrap output |
| --- | --- | --- |
| Repository secret | `AZURE_TENANT_ID` | `AZURE_TENANT_ID` |
| Repository secret | `AZURE_SUBSCRIPTION_ID` | `AZURE_SUBSCRIPTION_ID` |
| Repository secret | `AZURE_PLAN_CLIENT_ID` | `AZURE_PLAN_CLIENT_ID` |
| Repository variable | `TF_STATE_STORAGE_ACCOUNT` | `TF_STATE_STORAGE_ACCOUNT` |
| Environment secret (per stage) | `AZURE_CLIENT_ID` | `AZURE_CLIENT_IDS.<stage>` |

Token trust:

- Issuer `https://token.actions.githubusercontent.com`
- Audience `api://AzureADTokenExchange`
- Subject `repo:ORG@OWNER_ID/REPO@REPO_ID:pull_request` for pull-request plan (plan identity)
- Subject `repo:ORG@OWNER_ID/REPO@REPO_ID:environment:dev|uat|prod` for apply, manual plan, and destroy (deploy identity for that stage)

GitHub includes the numeric owner and repository ids in the OIDC subject for repositories created after 15 July 2026. Bootstrap reads those ids from the GitHub API and writes them into the federated credentials.

Each Azure job runs `azure/login@v3` with `id-token: write`, then Terraform uses `ARM_USE_CLI=true`. State keys are `azure-hello-dev.tfstate`, `azure-hello-uat.tfstate`, and `azure-hello-prod.tfstate`.

## 3. Deploy with GitHub Actions

Push to a stage branch (or run **Actions → Terraform → Run workflow**):

1. `terraform apply` with `infra/envs/<stage>.tfvars` (includes Front Door on every stage)
2. Deploy the function package with `Azure/functions-action`
3. Curl the origin URLs in `smoke_urls` (function, health, API Management, static website, load balancer) with retries for cold start. Front Door keys in that output are for manual checks only.

Pull requests into `dev`, `staging`, or `master` that touch `infra/**`, `web/**`, `functions/**`, or the workflow run **plan only** for that stage (`-lock=false`).

### Manual destroy

**Actions → Terraform → Run workflow**

- `action` = `destroy`
- `environment` = `dev` / `uat` / `prod`
- `confirm` = `destroy`

Prod destroy waits for the environment reviewer. A normal push cannot destroy a stack.

## 4. Local infra init (optional)

After bootstrap, if you want to plan a stage locally:

```bash
cd infra
az login
STAGE=dev   # or uat / prod
terraform init \
  -backend-config="storage_account_name=$(cd ../bootstrap && terraform output -raw TF_STATE_STORAGE_ACCOUNT)" \
  -backend-config="key=azure-hello-${STAGE}.tfstate"
terraform plan -var-file="envs/${STAGE}.tfvars"
```

Prefer GitHub Actions for apply so OIDC subjects match the stage environments.

## 5. Curl checks

After a green apply job:

```bash
cd infra
STAGE=prod
terraform output -json smoke_urls
# then curl each URL, for example:
curl -sS "$(terraform output -raw function_hello_url)"
curl -sS "$(terraform output -raw apim_hello_url)"
curl -sS "$(terraform output -raw web_url)"
curl -sS "$(terraform output -raw lb_hello_url)"   # hello from virtual machine
curl -sS "$(terraform output -raw frontdoor_web_url)"
curl -sSI "$(terraform output -raw frontdoor_cdn_url)"   # look for X-Served-By
```

## Teardown order

1. Destroy each stage with the workflow (`action=destroy`, `confirm=destroy`), starting with prod so Front Door billing stops.
2. Wait until the Front Door profile is gone in the Azure portal.
3. Optionally destroy bootstrap last (deletes remote state and the CI identities):

```bash
cd bootstrap
terraform destroy
```

## Repository layout

```
bootstrap/          one-time identity, state, OIDC trust (all stages)
infra/              app stack (storage, function, APIM, load balancer + VM, Front Door on every stage)
infra/envs/         per-stage tfvars (dev, uat, prod); committed because they hold no secrets
web/index.html      static frontend
functions/hello/    TypeScript Node.js 22 Function App
.github/workflows/  plan / apply / smoke / destroy per stage
scripts/            GitHub environment and secret setup
docs/               Archify specs + delivered HTML
```
