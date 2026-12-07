data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}

data "azurerm_resource_group" "app" {
  name = var.resource_group_name
}

locals {
  suffix                = substr(replace(data.azurerm_subscription.current.subscription_id, "-", ""), 0, 8)
  project_short         = substr(var.project_name, 0, 8)
  name_prefix           = "${var.project_name}-${var.environment}"
  storage_base          = "st${local.project_short}${var.environment}"
  web_storage_name      = "${local.storage_base}w${local.suffix}"
  function_storage_name = "${local.storage_base}f${local.suffix}"
  function_name         = "func-${local.name_prefix}-${local.suffix}"
  plan_name             = "asp-${local.name_prefix}-${local.suffix}"
  apim_name             = "apim-${local.name_prefix}-${local.suffix}"
  frontdoor_profile     = "afd-${local.name_prefix}-${local.suffix}"
  frontdoor_endpoint    = "afd${local.project_short}${var.environment}${local.suffix}"
  vnet_name             = "vnet-${local.name_prefix}"
  nsg_name              = "nsg-${local.name_prefix}-vm"
  lb_public_ip_name     = "pip-lb-${local.name_prefix}"
  lb_name               = "lb-${local.name_prefix}"
  nic_name              = "nic-${local.name_prefix}-vm"
  vm_name               = "vm-${local.name_prefix}"
  vm_computer_name      = "vm-${var.environment}"
  vm_location           = coalesce(var.vm_location, data.azurerm_resource_group.app.location)

  tags = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
    purpose     = "hello-stack"
  }
}
