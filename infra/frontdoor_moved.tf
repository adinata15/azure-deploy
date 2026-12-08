# State addresses used count when Front Door was optional. Keep the same
# resources after dropping the toggle so apply does not recreate the edge.

moved {
  from = azurerm_cdn_frontdoor_profile.hello[0]
  to   = azurerm_cdn_frontdoor_profile.hello
}

moved {
  from = azurerm_cdn_frontdoor_endpoint.hello[0]
  to   = azurerm_cdn_frontdoor_endpoint.hello
}

moved {
  from = azurerm_cdn_frontdoor_origin_group.web[0]
  to   = azurerm_cdn_frontdoor_origin_group.web
}

moved {
  from = azurerm_cdn_frontdoor_origin.web[0]
  to   = azurerm_cdn_frontdoor_origin.web
}

moved {
  from = azurerm_cdn_frontdoor_origin_group.function[0]
  to   = azurerm_cdn_frontdoor_origin_group.function
}

moved {
  from = azurerm_cdn_frontdoor_origin.function[0]
  to   = azurerm_cdn_frontdoor_origin.function
}

moved {
  from = azurerm_cdn_frontdoor_origin_group.apim[0]
  to   = azurerm_cdn_frontdoor_origin_group.apim
}

moved {
  from = azurerm_cdn_frontdoor_origin.apim[0]
  to   = azurerm_cdn_frontdoor_origin.apim
}

moved {
  from = azurerm_cdn_frontdoor_rule_set.headers[0]
  to   = azurerm_cdn_frontdoor_rule_set.headers
}

moved {
  from = azurerm_cdn_frontdoor_rule.served_by[0]
  to   = azurerm_cdn_frontdoor_rule.served_by
}

moved {
  from = azurerm_cdn_frontdoor_rule_set.rewrites[0]
  to   = azurerm_cdn_frontdoor_rule_set.rewrites
}

moved {
  from = azurerm_cdn_frontdoor_rule.cdn_to_api[0]
  to   = azurerm_cdn_frontdoor_rule.cdn_to_api
}

moved {
  from = azurerm_cdn_frontdoor_rule.gateway_to_hello[0]
  to   = azurerm_cdn_frontdoor_rule.gateway_to_hello
}

moved {
  from = azurerm_cdn_frontdoor_route.web[0]
  to   = azurerm_cdn_frontdoor_route.web
}

moved {
  from = azurerm_cdn_frontdoor_route.cdn[0]
  to   = azurerm_cdn_frontdoor_route.cdn
}

moved {
  from = azurerm_cdn_frontdoor_route.gateway[0]
  to   = azurerm_cdn_frontdoor_route.gateway
}

moved {
  from = azurerm_cdn_frontdoor_route.function[0]
  to   = azurerm_cdn_frontdoor_route.function
}
