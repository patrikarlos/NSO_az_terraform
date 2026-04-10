terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.80"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-${var.tag}"
  location = var.location
}

resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-${var.tag}"
  address_space       = ["10.0.1.0/24"]
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "sitelocal" {
  name                 = "site-local"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/27"]
}

resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-${var.tag}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location

  # SSH
  security_rule {
    name                       = "SSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # HTTP port 80/tcp
  security_rule {
    name                       = "HTTP"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # SNMP v2 (custom port 1611/udp)
  security_rule {
    name                       = "SNMPv2"
    priority                   = 1003
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_range     = "1611"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # HAProxy stats (8011/tcp)
  security_rule {
    name                       = "HAProxyStats"
    priority                   = 1004
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8011"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "assoc" {
  subnet_id                 = azurerm_subnet.sitelocal.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

resource "azurerm_public_ip" "pip" {
  count               = 2
  name                = "pip-${var.tag}-${count.index}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface" "nic" {
  count               = 5
  name                = "nic-${var.tag}-${count.index}"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.sitelocal.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = (
      count.index == 0 || count.index == 4 ?
      azurerm_public_ip.pip[count.index == 0 ? 0 : 1].id :
      null
    )
  }
}

locals {
  cloud_init = file("${path.module}/installScript.sh")
}

resource "azurerm_linux_virtual_machine" "vm" {
  count                 = 5
  name                  = "instance-${var.tag}-${count.index + 1}"
  resource_group_name   = azurerm_resource_group.rg.name
  location              = var.location
  size                  = var.vm_size
  admin_username        = "ubuntu"
  network_interface_ids = [azurerm_network_interface.nic[count.index].id]

  admin_ssh_key {
    username   = "ubuntu"
    public_key = file(var.ssh_public_key)
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
  
  os_disk {
    name                 = "osdisk-${var.tag}-${count.index}"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  custom_data = base64encode(local.cloud_init)
}

output "public_ips" {
  value = azurerm_public_ip.pip[*].ip_address
}

output "vm_private_ips" {
  value = [for n in azurerm_network_interface.nic : n.ip_configuration[0].private_ip_address]
}