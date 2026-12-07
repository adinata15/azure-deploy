variable "location" {
  type        = string
  description = "Azure region for the hello stack."
  default     = "eastus"
}

variable "environment" {
  type        = string
  description = "Deployment stage: dev, uat, or prod."

  validation {
    condition     = contains(["dev", "uat", "prod"], var.environment)
    error_message = "environment must be one of: dev, uat, prod."
  }
}

variable "enable_frontdoor" {
  type        = bool
  description = "Create Azure Front Door. Keep true only for prod to avoid the monthly base fee in lower stages."
  default     = false
}

variable "resource_group_name" {
  type        = string
  description = "Existing resource group created by bootstrap for this environment."
}

variable "project_name" {
  type        = string
  description = "Short project name used in globally unique resource names."
  default     = "azurehello"
}

variable "vm_size" {
  type        = string
  description = "Azure VM size for the hello virtual machine behind the load balancer."
  default     = "Standard_B1s"
}

variable "vm_location" {
  type        = string
  description = "Azure region for the load balancer, network, and VM. Null uses the resource group region. Set it when the subscription cannot create the VM size there."
  default     = null
}

variable "publisher_email" {
  type        = string
  description = "API Management publisher email."
  default     = "hello@example.com"
}

variable "publisher_name" {
  type        = string
  description = "API Management publisher name."
  default     = "Azure Hello"
}
