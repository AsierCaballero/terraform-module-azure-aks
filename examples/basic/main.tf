# ─────────────────────────────────────────────────────────────────
# Ejemplo: Cluster básico para dev/test
# Sin private cluster, un solo node pool, sin Defender
# ─────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 3.85" }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "example" {
  name     = "rg-aks-dev-example"
  location = "westeurope"
}

resource "azurerm_virtual_network" "example" {
  name                = "vnet-aks-dev"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.example.name
  virtual_network_name = azurerm_virtual_network.example.name
  address_prefixes     = ["10.0.1.0/24"]
}

module "aks" {
  source = "github.com/asier-caballero/terraform-module-azure-aks?ref=v1.0.0"

  cluster_name        = "aks-myapp-dev"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  environment         = "dev"
  vnet_subnet_id      = azurerm_subnet.aks.id

  # Dev: una sola zona, sin HA, sin Defender
  sku_tier                  = "Free"
  availability_zones        = ["1"]
  system_node_pool_vm_size  = "Standard_B2s"
  system_node_pool_autoscale = false
  system_node_pool_node_count = 1

  # Dev: no queremos cluster privado (facilita el acceso)
  private_cluster_enabled = false
  local_account_disabled  = false

  # Seguridad mínima para dev
  defender_enabled       = false
  azure_policy_enabled   = false
  log_retention_days     = 7

  tags = {
    environment = "dev"
    managed_by  = "terraform"
  }
}

output "cluster_name" { value = module.aks.cluster_name }
output "kube_config"  { value = module.aks.kube_config; sensitive = true }
