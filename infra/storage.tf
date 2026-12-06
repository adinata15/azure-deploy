resource "azurerm_storage_account" "web" {
  name                     = local.web_storage_name
  resource_group_name      = data.azurerm_resource_group.app.name
  location                 = data.azurerm_resource_group.app.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"

  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true

  # Network ACL: the static website endpoint must stay reachable from the internet
  # (Front Door Standard has no Private Link to storage). Blob API stays anonymous-off.
  public_network_access_enabled = true
  network_rules {
    default_action = "Allow"
    bypass         = ["AzureServices"]
  }

  tags = local.tags
}

resource "azurerm_storage_account_static_website" "web" {
  storage_account_id = azurerm_storage_account.web.id
  index_document     = "index.html"
}

data "azurerm_storage_container" "web" {
  name               = "$web"
  storage_account_id = azurerm_storage_account.web.id

  depends_on = [azurerm_storage_account_static_website.web]
}

resource "azurerm_storage_blob" "index" {
  name                   = "index.html"
  storage_container_id   = data.azurerm_storage_container.web.id
  type                   = "Block"
  content_type           = "text/html"
  source                 = "${path.module}/../web/index.html"
  content_md5            = filemd5("${path.module}/../web/index.html")
}
