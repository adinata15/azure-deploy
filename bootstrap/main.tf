data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}

# Repositories created after 2026-07-15 send immutable OIDC subjects:
# repo:<owner>@<owner id>/<repo>@<repo id>:...
data "http" "github_repository" {
  url = "https://api.github.com/repos/${var.github_org}/${var.github_repo}"

  request_headers = {
    Accept = "application/vnd.github+json"
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "GitHub repository lookup failed with HTTP ${self.status_code}."
    }
  }
}

locals {
  environments          = ["dev", "uat", "prod"]
  suffix                = substr(replace(data.azurerm_subscription.current.subscription_id, "-", ""), 0, 8)
  state_rg_name         = "rg-azure-hello-tfstate"
  state_account_name    = "st${var.project_name}tf${local.suffix}"
  plan_identity_name    = "id-${var.project_name}-gha-plan"
  github_issuer         = "https://token.actions.githubusercontent.com"
  github_audience       = "api://AzureADTokenExchange"
  github_repository     = jsondecode(data.http.github_repository.response_body)
  github_subject_prefix = "repo:${var.github_org}@${local.github_repository.owner.id}/${var.github_repo}@${local.github_repository.id}"

  # Built-in role id for Storage Blob Data Owner (used in the RBAC Administrator condition).
  storage_blob_data_owner_role_id = "b7e6dc6d-f1e8-4753-8033-0f276bb0955b"
  common_tags = {
    project    = var.project_name
    managed_by = "terraform"
    purpose    = "bootstrap"
  }
}

resource "azurerm_resource_group" "app" {
  for_each = toset(local.environments)

  name     = "rg-azure-hello-${each.key}"
  location = var.location
  tags = merge(local.common_tags, {
    environment = each.key
  })
}

resource "azurerm_resource_group" "state" {
  name     = local.state_rg_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_storage_account" "state" {
  name                     = local.state_account_name
  resource_group_name      = azurerm_resource_group.state.name
  location                 = azurerm_resource_group.state.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true

  # Network ACL: GitHub-hosted runners and local operators use the public endpoint.
  # Access is Entra ID only (shared keys off) and the container is private.
  public_network_access = "Enabled"
  network_rules {
    default_action = "Allow"
    bypass         = ["AzureServices"]
  }

  blob_properties {
    versioning_enabled = true
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
}

# The state account has shared keys off, so the operator needs a data-plane role
# to upload the seed state blobs below (subscription Owner has no blob data actions).
resource "azurerm_role_assignment" "operator_state_blob_owner" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

# The read-only plan identity can open an existing state blob but cannot create
# one, so pull-request plans fail at `terraform init` for a stage that has never
# been applied. Seed an empty state for stages that have no blob yet. dev is
# omitted on purpose: its real state already exists. After the first apply, CI
# owns the content and ignore_changes keeps a later bootstrap apply from
# resetting it.
resource "azurerm_storage_blob" "seed_state" {
  for_each = toset(["uat", "prod"])

  name                 = "azure-hello-${each.key}.tfstate"
  storage_container_id = azurerm_storage_container.state.id
  type                 = "Block"
  content_type         = "application/json"
  source_content = jsonencode({
    version           = 4
    terraform_version = "1.6.0"
    serial            = 0
    lineage           = uuidv5("dns", "azure-hello-${each.key}.tfstate")
    outputs           = {}
    resources         = []
    check_results     = null
  })

  depends_on = [azurerm_role_assignment.operator_state_blob_owner]

  lifecycle {
    ignore_changes = [source_content, content_md5, content_type]
  }
}

resource "azurerm_user_assigned_identity" "gha_deploy" {
  for_each = toset(local.environments)

  name                = "id-${var.project_name}-gha-${each.key}"
  location            = azurerm_resource_group.state.location
  resource_group_name = azurerm_resource_group.state.name
  tags = merge(local.common_tags, {
    environment = each.key
  })
}

resource "azurerm_federated_identity_credential" "deploy_environment" {
  for_each = toset(local.environments)

  name                      = "github-environment-${each.key}"
  audience                  = [local.github_audience]
  issuer                    = local.github_issuer
  subject                   = "${local.github_subject_prefix}:environment:${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.gha_deploy[each.key].id
}

resource "azurerm_role_assignment" "deploy_app_contributor" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.gha_deploy[each.key].principal_id
}

resource "azurerm_role_assignment" "deploy_app_blob_data" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.gha_deploy[each.key].principal_id
}

# Contributor cannot write role assignments, but infra/function.tf gives the
# Function App identity Storage Blob Data Owner on its package account. Grant
# the deploy identity the narrowest role that allows it: RBAC Administrator on
# its own resource group, limited by an ABAC condition to creating and deleting
# Storage Blob Data Owner assignments only.
resource "azurerm_role_assignment" "deploy_app_rbac_admin" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = azurerm_user_assigned_identity.gha_deploy[each.key].principal_id
  principal_type       = "ServicePrincipal"

  condition_version = "2.0"
  condition         = <<-EOT
    ((!(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})) OR (@Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.storage_blob_data_owner_role_id}})) AND ((!(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})) OR (@Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.storage_blob_data_owner_role_id}}))
  EOT
}

resource "azurerm_role_assignment" "deploy_state_blob_data" {
  for_each = toset(local.environments)

  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.gha_deploy[each.key].principal_id
}

resource "azurerm_user_assigned_identity" "gha_plan" {
  name                = local.plan_identity_name
  location            = azurerm_resource_group.state.location
  resource_group_name = azurerm_resource_group.state.name
  tags                = local.common_tags
}

resource "azurerm_federated_identity_credential" "plan_pull_request" {
  name                      = "github-pull-request"
  audience                  = [local.github_audience]
  issuer                    = local.github_issuer
  subject                   = "${local.github_subject_prefix}:pull_request"
  user_assigned_identity_id = azurerm_user_assigned_identity.gha_plan.id
}

resource "azurerm_role_assignment" "plan_app_reader" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.gha_plan.principal_id
}

resource "azurerm_role_assignment" "plan_app_storage_key_operator" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Storage Account Key Operator Service Role"
  principal_id         = azurerm_user_assigned_identity.gha_plan.principal_id
}

# Once a stage exists, terraform plan refreshes the Function App settings and the
# static website blob. Reader cannot list app settings, so add one read action,
# and the plan identity needs data-plane blob read because the provider uses Entra ID.
resource "azurerm_role_definition" "plan_site_config_reader" {
  name        = "${var.project_name}-plan-site-config-reader"
  scope       = data.azurerm_subscription.current.id
  description = "Read-only: list Function App configuration (app settings) for terraform plan."

  permissions {
    actions     = ["Microsoft.Web/sites/config/list/action"]
    not_actions = []
  }

  assignable_scopes = [data.azurerm_subscription.current.id]
}

resource "azurerm_role_assignment" "plan_app_site_config_reader" {
  for_each = toset(local.environments)

  scope              = azurerm_resource_group.app[each.key].id
  role_definition_id = azurerm_role_definition.plan_site_config_reader.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.gha_plan.principal_id
}

resource "azurerm_role_assignment" "plan_app_blob_reader" {
  for_each = toset(local.environments)

  scope                = azurerm_resource_group.app[each.key].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.gha_plan.principal_id
}

resource "azurerm_role_assignment" "plan_state_blob_reader" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.gha_plan.principal_id
}
