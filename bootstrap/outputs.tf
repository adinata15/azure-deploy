output "AZURE_TENANT_ID" {
  description = "Entra tenant id for azure/login@v3 (GitHub repository secret)."
  value       = data.azurerm_client_config.current.tenant_id
}

output "AZURE_SUBSCRIPTION_ID" {
  description = "Subscription id for azure/login@v3 (GitHub repository secret)."
  value       = data.azurerm_subscription.current.subscription_id
}

output "AZURE_PLAN_CLIENT_ID" {
  description = "Managed identity client id for pull-request terraform plan (GitHub repository secret)."
  value       = azurerm_user_assigned_identity.gha_plan.client_id
}

output "AZURE_CLIENT_IDS" {
  description = "Deploy identity client ids keyed by environment (GitHub environment secret AZURE_CLIENT_ID)."
  value = {
    for env in local.environments :
    env => azurerm_user_assigned_identity.gha_deploy[env].client_id
  }
}

output "TF_STATE_STORAGE_ACCOUNT" {
  description = "Remote state storage account name (GitHub repository variable)."
  value       = azurerm_storage_account.state.name
}

output "TF_STATE_RESOURCE_GROUP" {
  description = "Resource group that holds the Terraform state storage account."
  value       = azurerm_resource_group.state.name
}

output "TF_STATE_CONTAINER" {
  description = "Blob container for Terraform state."
  value       = azurerm_storage_container.state.name
}

output "app_resource_group_names" {
  description = "Resource groups for the hello stacks, keyed by environment."
  value = {
    for env in local.environments :
    env => azurerm_resource_group.app[env].name
  }
}

output "github_oidc_subjects" {
  description = "Federated credential subjects trusted by the managed identities."
  value = merge(
    {
      pull_request = azurerm_federated_identity_credential.plan_pull_request.subject
    },
    {
      for env in local.environments :
      "environment_${env}" => azurerm_federated_identity_credential.deploy_environment[env].subject
    }
  )
}
