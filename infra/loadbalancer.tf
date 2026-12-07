resource "azurerm_virtual_network" "vm" {
  name                = local.vnet_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name
  address_space       = ["10.0.0.0/16"]

  tags = local.tags
}

resource "azurerm_subnet" "vm" {
  name                 = "snet-vm"
  resource_group_name  = data.azurerm_resource_group.app.name
  virtual_network_name = azurerm_virtual_network.vm.name
  address_prefixes     = ["10.0.1.0/24"]

  # The subnet references the VNet by name, so a VNet replacement (for example a
  # region change) keeps the same id and would otherwise leave the new VNet empty.
  lifecycle {
    replace_triggered_by = [azurerm_virtual_network.vm]
  }
}

# NSG on the VM network interface: HTTP from the internet (through the load balancer)
# and the Azure health probe. No SSH rule, so the admin key has no network path.
resource "azurerm_network_security_group" "vm" {
  name                = local.nsg_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name

  security_rule {
    name                       = "allow-http-internet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-http-lb-probe"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  tags = local.tags
}

resource "azurerm_public_ip" "lb" {
  name                = local.lb_public_ip_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name
  sku                 = "Standard"
  allocation_method   = "Static"

  tags = local.tags
}

resource "azurerm_lb" "hello" {
  name                = local.lb_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name
  sku                 = "Standard"

  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.lb.id
  }

  tags = local.tags
}

resource "azurerm_lb_backend_address_pool" "vm" {
  name            = "vm-pool"
  loadbalancer_id = azurerm_lb.hello.id
}

resource "azurerm_lb_probe" "http" {
  name                = "http-probe"
  loadbalancer_id     = azurerm_lb.hello.id
  protocol            = "Http"
  port                = 80
  request_path        = "/"
  interval_in_seconds = 5
  number_of_probes    = 2
}

resource "azurerm_lb_rule" "http" {
  name                           = "http"
  loadbalancer_id                = azurerm_lb.hello.id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "public"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.vm.id]
  probe_id                       = azurerm_lb_probe.http.id
  disable_outbound_snat          = true
}

# Outbound internet for the VM without a public IP on its own NIC.
resource "azurerm_lb_outbound_rule" "vm" {
  name                    = "vm-outbound"
  loadbalancer_id         = azurerm_lb.hello.id
  protocol                = "All"
  backend_address_pool_id = azurerm_lb_backend_address_pool.vm.id

  frontend_ip_configuration {
    name = "public"
  }
}

resource "azurerm_network_interface" "vm" {
  name                = local.nic_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.vm.id
    private_ip_address_allocation = "Dynamic"
  }

  tags = local.tags
}

resource "azurerm_network_interface_security_group_association" "vm" {
  network_interface_id      = azurerm_network_interface.vm.id
  network_security_group_id = azurerm_network_security_group.vm.id
}

resource "azurerm_network_interface_backend_address_pool_association" "vm" {
  network_interface_id    = azurerm_network_interface.vm.id
  ip_configuration_name   = "internal"
  backend_address_pool_id = azurerm_lb_backend_address_pool.vm.id
}

# Azure requires an admin credential. The key is generated here, never output,
# and has no network path because the NSG has no SSH rule.
resource "tls_private_key" "vm_admin" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "azurerm_linux_virtual_machine" "hello" {
  name                = local.vm_name
  computer_name       = local.vm_computer_name
  location            = local.vm_location
  resource_group_name = data.azurerm_resource_group.app.name
  size                = var.vm_size
  admin_username      = "azurehello"

  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.vm.id]

  admin_ssh_key {
    username   = "azurehello"
    public_key = tls_private_key.vm_admin.public_key_openssh
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  custom_data = base64encode(file("${path.module}/cloud-init.yaml"))

  tags = local.tags

  depends_on = [azurerm_lb_outbound_rule.vm]
}
