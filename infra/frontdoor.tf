resource "azurerm_cdn_frontdoor_profile" "hello" {
  name                = local.frontdoor_profile
  resource_group_name = data.azurerm_resource_group.app.name
  sku_name            = "Standard_AzureFrontDoor"

  tags = local.tags
}

resource "azurerm_cdn_frontdoor_endpoint" "hello" {
  name                     = local.frontdoor_endpoint
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
  enabled                  = true

  tags = local.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "web" {
  name                     = "web-origin-group"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
  session_affinity_enabled = false

  restore_traffic_time_to_healed_or_new_endpoint_in_minutes = 10

  health_probe {
    interval_in_seconds = 240
    path                = "/index.html"
    protocol            = "Https"
    request_type        = "HEAD"
  }

  load_balancing {
    additional_latency_in_milliseconds = 0
    sample_size                        = 16
    successful_samples_required        = 3
  }
}

resource "azurerm_cdn_frontdoor_origin" "web" {
  name                          = "web-origin"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.web.id
  enabled                       = true

  certificate_name_check_enabled = true
  host_name                      = azurerm_storage_account.web.primary_web_host
  origin_host_header             = azurerm_storage_account.web.primary_web_host
  http_port                      = 80
  https_port                     = 443
  priority                       = 1
  weight                         = 1000
}

resource "azurerm_cdn_frontdoor_origin_group" "function" {
  name                     = "function-origin-group"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
  session_affinity_enabled = false

  restore_traffic_time_to_healed_or_new_endpoint_in_minutes = 10

  health_probe {
    interval_in_seconds = 240
    path                = "/api/health"
    protocol            = "Https"
    request_type        = "HEAD"
  }

  load_balancing {
    additional_latency_in_milliseconds = 0
    sample_size                        = 16
    successful_samples_required        = 3
  }
}

resource "azurerm_cdn_frontdoor_origin" "function" {
  name                          = "function-origin"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.function.id
  enabled                       = true

  certificate_name_check_enabled = true
  host_name                      = azurerm_function_app_flex_consumption.hello.default_hostname
  origin_host_header             = azurerm_function_app_flex_consumption.hello.default_hostname
  http_port                      = 80
  https_port                     = 443
  priority                       = 1
  weight                         = 1000
}

resource "azurerm_cdn_frontdoor_origin_group" "apim" {
  name                     = "apim-origin-group"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
  session_affinity_enabled = false

  restore_traffic_time_to_healed_or_new_endpoint_in_minutes = 10

  health_probe {
    interval_in_seconds = 240
    path                = "/hello"
    protocol            = "Https"
    request_type        = "GET"
  }

  load_balancing {
    additional_latency_in_milliseconds = 0
    sample_size                        = 16
    successful_samples_required        = 3
  }
}

resource "azurerm_cdn_frontdoor_origin" "apim" {
  name                          = "apim-origin"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.apim.id
  enabled                       = true

  certificate_name_check_enabled = true
  host_name                      = replace(azurerm_api_management.hello.gateway_url, "https://", "")
  origin_host_header             = replace(azurerm_api_management.hello.gateway_url, "https://", "")
  http_port                      = 80
  https_port                     = 443
  priority                       = 1
  weight                         = 1000
}

resource "azurerm_cdn_frontdoor_rule_set" "headers" {
  name                     = "headers"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
}

resource "azurerm_cdn_frontdoor_rule" "served_by" {
  name                      = "servedby"
  cdn_frontdoor_rule_set_id = azurerm_cdn_frontdoor_rule_set.headers.id
  order                     = 1
  behaviour_on_match        = "Continue"

  actions {
    modify_response_header {
      operator     = "Overwrite"
      header_name  = "X-Served-By"
      header_value = "azure-front-door"
    }
  }

  depends_on = [
    azurerm_cdn_frontdoor_origin.web,
    azurerm_cdn_frontdoor_origin.function,
    azurerm_cdn_frontdoor_origin.apim,
    azurerm_cdn_frontdoor_origin_group.web,
    azurerm_cdn_frontdoor_origin_group.function,
    azurerm_cdn_frontdoor_origin_group.apim,
  ]
}

resource "azurerm_cdn_frontdoor_rule_set" "rewrites" {
  name                     = "rewrites"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.hello.id
}

resource "azurerm_cdn_frontdoor_rule" "cdn_to_api" {
  name                      = "cdntoapi"
  cdn_frontdoor_rule_set_id = azurerm_cdn_frontdoor_rule_set.rewrites.id
  order                     = 1
  behaviour_on_match        = "Continue"

  conditions {
    request_path {
      operator = "Equal"
      values   = ["cdn"]
    }
  }

  actions {
    url_rewrite {
      source_pattern                  = "/cdn"
      destination_path                = "/api/cdn"
      preserve_unmatched_path_enabled = false
    }
  }

  depends_on = [
    azurerm_cdn_frontdoor_origin.function,
    azurerm_cdn_frontdoor_origin_group.function,
  ]
}

resource "azurerm_cdn_frontdoor_rule" "gateway_to_hello" {
  name                      = "gatewaytohello"
  cdn_frontdoor_rule_set_id = azurerm_cdn_frontdoor_rule_set.rewrites.id
  order                     = 2
  behaviour_on_match        = "Continue"

  conditions {
    request_path {
      operator = "Equal"
      values   = ["gateway"]
    }
  }

  actions {
    url_rewrite {
      source_pattern                  = "/gateway"
      destination_path                = "/hello"
      preserve_unmatched_path_enabled = false
    }
  }

  depends_on = [
    azurerm_cdn_frontdoor_origin.apim,
    azurerm_cdn_frontdoor_origin_group.apim,
  ]
}

resource "azurerm_cdn_frontdoor_route" "web" {
  name                          = "web-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.hello.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.web.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.web.id]
  cdn_frontdoor_rule_set_ids    = [azurerm_cdn_frontdoor_rule_set.headers.id]
  enabled                       = true

  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  patterns_to_match      = ["/", "/index.html"]
  supported_protocols    = ["Http", "Https"]
  link_to_default_domain = true

  cache {
    query_string_caching_behavior = "IgnoreQueryString"
    compression_enabled           = true
    content_types_to_compress     = ["text/html", "text/plain", "text/css", "application/javascript"]
  }

  depends_on = [
    azurerm_cdn_frontdoor_rule.served_by,
    azurerm_cdn_frontdoor_rule.cdn_to_api,
    azurerm_cdn_frontdoor_rule.gateway_to_hello,
  ]
}

resource "azurerm_cdn_frontdoor_route" "cdn" {
  name                          = "cdn-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.hello.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.function.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.function.id]
  cdn_frontdoor_rule_set_ids    = [azurerm_cdn_frontdoor_rule_set.headers.id, azurerm_cdn_frontdoor_rule_set.rewrites.id]
  enabled                       = true

  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  patterns_to_match      = ["/cdn"]
  # An exact pattern is not visible to a URL rewrite rule, which only sees the
  # path after the match. Origin path is the path the function receives.
  cdn_frontdoor_origin_path = "/api/cdn"
  supported_protocols    = ["Http", "Https"]
  link_to_default_domain = true

  cache {
    query_string_caching_behavior = "IgnoreQueryString"
    compression_enabled           = true
    content_types_to_compress     = ["text/html", "text/plain"]
  }

  depends_on = [
    azurerm_cdn_frontdoor_rule.served_by,
    azurerm_cdn_frontdoor_rule.cdn_to_api,
    azurerm_cdn_frontdoor_rule.gateway_to_hello,
  ]
}

resource "azurerm_cdn_frontdoor_route" "gateway" {
  name                          = "gateway-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.hello.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.apim.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.apim.id]
  cdn_frontdoor_rule_set_ids    = [azurerm_cdn_frontdoor_rule_set.headers.id, azurerm_cdn_frontdoor_rule_set.rewrites.id]
  enabled                       = true

  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  patterns_to_match      = ["/gateway"]
  # An exact pattern is not visible to a URL rewrite rule, which only sees the
  # path after the match. Origin path is the path API Management receives.
  cdn_frontdoor_origin_path = "/hello"
  supported_protocols    = ["Http", "Https"]
  link_to_default_domain = true

  depends_on = [
    azurerm_cdn_frontdoor_rule.served_by,
    azurerm_cdn_frontdoor_rule.cdn_to_api,
    azurerm_cdn_frontdoor_rule.gateway_to_hello,
  ]
}

resource "azurerm_cdn_frontdoor_route" "function" {
  name                          = "function-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.hello.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.apim.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.apim.id]
  cdn_frontdoor_rule_set_ids    = [azurerm_cdn_frontdoor_rule_set.headers.id]
  enabled                       = true

  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  patterns_to_match      = ["/function"]
  supported_protocols    = ["Http", "Https"]
  link_to_default_domain = true

  depends_on = [
    azurerm_cdn_frontdoor_rule.served_by,
    azurerm_cdn_frontdoor_rule.cdn_to_api,
    azurerm_cdn_frontdoor_rule.gateway_to_hello,
  ]
}
