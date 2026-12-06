# Azure hello stack on free credit

Credit-safe Azure reference stack with Terraform and GitHub Actions OIDC.

- Azure Blob Storage static website — **object storage** (S3-style frontend)
- Azure Functions Flex Consumption — **serverless compute**
- Azure API Management Consumption — **API gateway**
- Azure Front Door Standard — **CDN** + global load balancer — **prod only**
- Azure platform DNS — **DNS** (default `*.azurefd.net`, `*.azure-api.net`, `*.azurewebsites.net`, `*.web.core.windows.net` hostnames)
- Microsoft Entra ID with GitHub OIDC — **identity and access management (IAM)**
- Azure role assignments (RBAC) — **authorization**

Three stages on one subscription: **dev**, **uat**, and **prod**. Each stage has its own resource group, Terraform state file, deploy identity, and GitHub environment. Front Door runs in prod only so the monthly base fee is paid once.

Azure default hostnames only. No custom DNS zone, Application Gateway, regional load balancer, or VNet.

## Access control

All services use public Azure endpoints. There is no virtual network, so there is no network security group (NSG, the Azure security group). An NSG attaches only to a subnet or network interface and cannot filter Blob Storage, Functions, API Management, or Front Door.

| Layer | Azure control | Setting in this repo |
| --- | --- | --- |
| Security group (NSG) | `azurerm_network_security_group` | None. No VNet or subnet exists. |
| Network ACL (storage firewall) | `network_rules` on each storage account | `default_action = "Allow"`, `bypass = ["AzureServices"]`, `public_network_access_enabled = true` on the web, function, and Terraform state accounts |
| Container ACL | `container_access_type` | `private` on `function-releases` and `tfstate`; `allow_nested_items_to_be_public = false` on every account, so the blob API has no anonymous read |
| Public read path | Static website endpoint | `https://<web>.web.core.windows.net/` only |
| Authentication | Managed identity + Entra ID | Function package storage uses `Storage Blob Data Owner` for the function identity; state storage has shared keys off |
| Transport | TLS | `min_tls_version = "TLS1_2"`, HTTPS only |

Why the storage network ACL stays on Allow: the firewall applies to the static website endpoint, Front Door Standard cannot reach storage through Private Link, and GitHub-hosted runners use dynamic IPs. A `Deny` default would break the public page, the CDN origin, and CI.

The function endpoints and the API Management gateway are anonymous on purpose so the curl checks work (`authLevel = "anonymous"`, `subscription_required = false`).

## Diagrams

- [Runtime architecture](docs/azure-hello-architecture.html) — request path and hello replies
- [Deploy path](docs/azure-hello-deploy.html) — bootstrap, OIDC, plan, apply, smoke

Regenerate from specs:

```bash
node ~/.claude/skills/archify/bin/archify.mjs deliver architecture docs/archify/architecture.json docs/azure-hello-architecture.html --quality showcase
node ~/.claude/skills/archify/bin/archify.mjs deliver workflow docs/archify/deploy.json docs/azure-hello-deploy.html --quality showcase
```

## Stages

| Stage | Azure resource group | GitHub environment | Branch | Front Door |
| --- | --- | --- | --- | --- |
| dev | `rg-azure-hello-dev` | `dev` | `develop` | no |
| uat | `rg-azure-hello-uat` | `uat` | `uat` | no |
| prod | `rg-azure-hello-prod` | `prod` | `main` | yes |

Promotion flow:

1. Merge into `develop` → apply **dev**
2. Merge `develop` into `uat` → apply **uat**
3. Merge `uat` into `main` → apply **prod** (waits for a GitHub environment reviewer)

Pull requests into those branches run **plan only** for the matching stage.

## What each URL returns

| URL | Body | Stages |
| --- | --- | --- |
| `https://<func>.azurewebsites.net/api/function` | `hello from function` | all |
| `https://<func>.azurewebsites.net/api/health` | `ok` | all |
| `https://<apim>.azure-api.net/hello` | `hello from api gateway` | all |
| `https://<apim>.azure-api.net/function` | `hello from function` | all |
| `https://<web>.web.core.windows.net/` | page text `hello from blob storage` | all |
| `https://<endpoint>.azurefd.net/` | same page, cached, `X-Served-By: azure-front-door` | prod |
| `https://<endpoint>.azurefd.net/cdn` | `hello from cdn` | prod |
| `https://<endpoint>.azurefd.net/gateway` | `hello from api gateway` | prod |
| `https://<endpoint>.azurefd.net/function` | `hello from function` | prod |

Terraform prints every URL in `infra` outputs after apply. `smoke_urls` omits Front Door keys when `enable_frontdoor` is false.

## Free credit guide

1. Create an [Azure free account](https://azure.microsoft.com/free/) and copy the subscription id. Confirm the current **$200 / 30 days** credit and always-free quotas in the portal before you apply.
2. Expect **Front Door Standard** (prod only) to be the main draw on that credit. It has a monthly base fee even at zero traffic. Storage, Functions Flex Consumption, and API Management Consumption stay near zero at hello-world volume. Check current pricing before you leave the stack running.
3. Do not convert the subscription to uncapped pay-as-you-go until you intend to keep the stack.
4. Destroy the prod stack the same day if the goal is to keep the credit. Front Door keeps billing until Azure finishes deleting it. Dev and uat skip Front Door.

Left out on purpose (they burn credit fast): Application Gateway, regional Load Balancer, Front Door Premium, API Management Developer/Standard, Log Analytics, second region, Front Door in every stage.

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
- Deploy identities `id-azurehello-gha-dev|uat|prod` with federated credentials for `repo:ORG/REPO:environment:dev|uat|prod`
- Plan identity `id-azurehello-gha-plan` with a federated credential for `repo:ORG/REPO:pull_request`
- Role assignments: each deploy identity is **Contributor** and **Storage Blob Data Contributor** on its app resource group, and **Storage Blob Data Contributor** on the state account; the plan identity is **Reader** and **Storage Account Key Operator Service Role** on the three app resource groups, and **Storage Blob Data Reader** on the state account

Bootstrap state stays local and is gitignored. CI cannot delete the state account or the identities.

## 2. GitHub branches, environments, and OIDC

Create long-lived branches from `main`:

```bash
git branch develop main
git branch uat main
git push -u origin develop
git push -u origin uat
```

After bootstrap, wire secrets and environments:

```bash
chmod +x scripts/setup-github-environments.sh
./scripts/setup-github-environments.sh
# or: ./scripts/setup-github-environments.sh OWNER/REPO
```

The script creates GitHub environments **`dev`**, **`uat`**, and **`prod`**, limits each to its branch (`develop`, `uat`, `main`), adds the logged-in user as a required reviewer on **prod** (self-approval allowed), and writes:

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
- Subject `repo:ORG/REPO:pull_request` for pull-request plan (plan identity)
- Subject `repo:ORG/REPO:environment:dev|uat|prod` for apply, manual plan, and destroy (deploy identity for that stage)

Each Azure job runs `azure/login@v3` with `id-token: write`, then Terraform uses `ARM_USE_CLI=true`. State keys are `azure-hello-dev.tfstate`, `azure-hello-uat.tfstate`, and `azure-hello-prod.tfstate`.

## 3. Deploy with GitHub Actions

Push to a stage branch (or run **Actions → Terraform → Run workflow**):

1. `terraform apply` with `infra/envs/<stage>.tfvars` (Front Door only when `enable_frontdoor = true`)
2. Deploy the function package with `Azure/functions-action`
3. Curl every URL in `smoke_urls` with retries for cold start

Pull requests into `develop`, `uat`, or `main` that touch `infra/**`, `web/**`, `functions/**`, or the workflow run **plan only** for that stage (`-lock=false`).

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
# prod only:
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
infra/              app stack (storage, function, APIM, Front Door on prod)
infra/envs/         per-stage tfvars (dev, uat, prod)
web/index.html      static frontend
functions/hello/    TypeScript Node.js 22 Function App
.github/workflows/  plan / apply / smoke / destroy per stage
scripts/            GitHub environment and secret setup
docs/               Archify specs + delivered HTML
```
