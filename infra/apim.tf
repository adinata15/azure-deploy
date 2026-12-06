resource "azurerm_api_management" "hello" {
  name                = local.apim_name
  location            = data.azurerm_resource_group.app.location
  resource_group_name = data.azurerm_resource_group.app.name
  publisher_name      = var.publisher_name
  publisher_email     = var.publisher_email
  sku_name            = "Consumption_0"

  tags = local.tags
}

resource "azurerm_api_management_api" "hello" {
  name                  = "hello-api"
  resource_group_name   = data.azurerm_resource_group.app.name
  api_management_name   = azurerm_api_management.hello.name
  revision              = "1"
  display_name          = "Hello API"
  path                  = ""
  protocols             = ["https"]
  subscription_required = false
  service_url           = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api"
}

resource "azurerm_api_management_backend" "function" {
  name                = "function-backend"
  resource_group_name = data.azurerm_resource_group.app.name
  api_management_name = azurerm_api_management.hello.name
  protocol            = "http"
  url                 = "https://${azurerm_function_app_flex_consumption.hello.default_hostname}/api"
}

resource "azurerm_api_management_api_operation" "hello" {
  operation_id        = "get-hello"
  api_name            = azurerm_api_management_api.hello.name
  api_management_name = azurerm_api_management.hello.name
  resource_group_name = data.azurerm_resource_group.app.name
  display_name        = "Hello from API gateway"
  method              = "GET"
  url_template        = "/hello"
}

resource "azurerm_api_management_api_operation_policy" "hello" {
  api_name            = azurerm_api_management_api_operation.hello.api_name
  api_management_name = azurerm_api_management_api_operation.hello.api_management_name
  resource_group_name = azurerm_api_management_api_operation.hello.resource_group_name
  operation_id        = azurerm_api_management_api_operation.hello.operation_id

  xml_content = <<-XML
    <policies>
      <inbound>
        <base />
        <return-response>
          <set-status code="200" reason="OK" />
          <set-header name="Content-Type" exists-action="override">
            <value>text/plain; charset=utf-8</value>
          </set-header>
          <set-body>hello from api gateway</set-body>
        </return-response>
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML
}

resource "azurerm_api_management_api_operation" "function" {
  operation_id        = "get-function"
  api_name            = azurerm_api_management_api.hello.name
  api_management_name = azurerm_api_management.hello.name
  resource_group_name = data.azurerm_resource_group.app.name
  display_name        = "Proxy to function"
  method              = "GET"
  url_template        = "/function"
}

resource "azurerm_api_management_api_operation_policy" "function" {
  api_name            = azurerm_api_management_api_operation.function.api_name
  api_management_name = azurerm_api_management_api_operation.function.api_management_name
  resource_group_name = azurerm_api_management_api_operation.function.resource_group_name
  operation_id        = azurerm_api_management_api_operation.function.operation_id

  xml_content = <<-XML
    <policies>
      <inbound>
        <base />
        <set-backend-service backend-id="${azurerm_api_management_backend.function.name}" />
        <rewrite-uri template="/function" />
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML
}
