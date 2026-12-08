output "environment" {
  description = "Deployment stage for this stack."
  value       = var.environment
}

output "function_hostname" {
  description = "Azure Functions default hostname."
  value       = azurerm_function_app_flex_consumption.hello.default_hostname
}

output "function_hello_url" {
  description = "Direct function hello URL."
  value       = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api/function"
}

output "function_health_url" {
  description = "Function health probe URL."
  value       = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api/health"
}

output "function_cdn_url" {
  description = "Function CDN body URL (also reachable via Front Door /cdn)."
  value       = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api/cdn"
}

output "apim_gateway_url" {
  description = "API Management gateway base URL."
  value       = azurerm_api_management.hello.gateway_url
}

output "apim_hello_url" {
  description = "API Management hello URL."
  value       = "${azurerm_api_management.hello.gateway_url}/hello"
}

output "apim_function_url" {
  description = "API Management proxy-to-function URL."
  value       = "${azurerm_api_management.hello.gateway_url}/function"
}

output "web_hostname" {
  description = "Blob Storage static website hostname."
  value       = azurerm_storage_account.web.primary_web_host
}

output "web_url" {
  description = "Static website root URL."
  value       = azurerm_storage_account.web.primary_web_endpoint
}

output "frontdoor_endpoint_hostname" {
  description = "Front Door endpoint hostname."
  value       = azurerm_cdn_frontdoor_endpoint.hello.host_name
}

output "frontdoor_endpoint_id" {
  description = "Front Door endpoint resource id."
  value       = azurerm_cdn_frontdoor_endpoint.hello.id
}

output "frontdoor_web_url" {
  description = "Front Door cached static page."
  value       = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/"
}

output "frontdoor_cdn_url" {
  description = "Front Door cached CDN hello."
  value       = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/cdn"
}

output "frontdoor_gateway_url" {
  description = "Front Door path to API Management hello."
  value       = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/gateway"
}

output "frontdoor_function_url" {
  description = "Front Door full chain through API Management to the function."
  value       = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/function"
}

output "lb_public_ip" {
  description = "Public IP address of the load balancer."
  value       = azurerm_public_ip.lb.ip_address
}

output "lb_hello_url" {
  description = "Load balancer hello URL (HTTP; a regional load balancer does not terminate TLS)."
  value       = "http://${azurerm_public_ip.lb.ip_address}/"
}

output "function_app_name" {
  description = "Function app name for Azure/functions-action deploy."
  value       = azurerm_function_app_flex_consumption.hello.name
}

output "smoke_urls" {
  description = "Hello URLs for manual curl checks. CI smoke curls only the origin keys (function, health, APIM, web, load balancer). Front Door keys are for manual checks after edge propagation."
  value = {
    function_direct    = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api/function"
    function_health    = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api/health"
    apim_hello         = "${azurerm_api_management.hello.gateway_url}/hello"
    apim_function      = "${azurerm_api_management.hello.gateway_url}/function"
    web_static         = azurerm_storage_account.web.primary_web_endpoint
    lb_hello           = "http://${azurerm_public_ip.lb.ip_address}/"
    frontdoor_web      = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/"
    frontdoor_cdn      = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/cdn"
    frontdoor_gateway  = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/gateway"
    frontdoor_function = "https://${azurerm_cdn_frontdoor_endpoint.hello.host_name}/function"
  }
}
