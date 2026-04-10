# ─────────────────────────────────────────────────────────────────
# Ejemplo: Cluster de producción privado con múltiples node pools
# Copia este archivo a tu directorio de Terraform y ajusta las vars
# ─────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 3.85" }
  }
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "stfstateprod"
    container_name       = "tfstate"
    key                  = "aks-production.tfstate"
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = true
    }
    key_vault {
      purge_soft_delete_on_destroy = false
    }
  }
}

# ── Data sources para infraestructura existente ───────────────────
data "azurerm_resource_group" "main" {
  name = var.resource_group_name
}

data "azurerm_subnet" "aks_nodes" {
  name                 = "snet-aks-nodes"
  virtual_network_name = var.vnet_name
  resource_group_name  = var.network_resource_group_name
}

data "azurerm_subnet" "aks_pods" {
  name                 = "snet-aks-pods"
  virtual_network_name = var.vnet_name
  resource_group_name  = var.network_resource_group_name
}

data "azurerm_container_registry" "main" {
  name                = var.acr_name
  resource_group_name = var.resource_group_name
}

# ── Módulo AKS ────────────────────────────────────────────────────
module "aks" {
  source = "github.com/asier-caballero/terraform-module-azure-aks?ref=v1.0.0"
  # Fuente local durante desarrollo: source = "../../"

  # Identificación
  cluster_name        = "aks-${var.project}-prod"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  environment         = "prod"

  # Kubernetes
  kubernetes_version        = "1.29"
  sku_tier                  = "Standard"   # SLA 99.9% del API server
  automatic_channel_upgrade = "patch"      # Aplica automáticamente patches de seguridad

  # Red — Azure CNI con subnet dedicada para pods
  vnet_subnet_id = data.azurerm_subnet.aks_nodes.id
  pod_subnet_id  = data.azurerm_subnet.aks_pods.id
  network_plugin = "azure"
  network_policy = "azure"
  outbound_type  = "userDefinedRouting"   # Salida via UDR/Firewall

  # System node pool — solo cargas críticas de K8s
  system_node_pool_vm_size  = "Standard_D4s_v3"
  system_node_pool_autoscale = true
  system_node_pool_min_count = 3
  system_node_pool_max_count = 5

  # Node pools de usuario
  additional_node_pools = {
    # Pool para aplicaciones generales
    "general" = {
      vm_size    = "Standard_D4s_v3"
      autoscale  = true
      min_count  = 3
      max_count  = 20
      node_taints = []
      node_labels = { "workload" = "general" }
    }
    # Pool para cargas de trabajo intensivas en memoria
    "memory" = {
      vm_size    = "Standard_E8s_v3"
      autoscale  = true
      min_count  = 1
      max_count  = 5
      node_taints = ["workload=memory:NoSchedule"]
      node_labels = { "workload" = "memory-intensive" }
    }
    # Pool Spot para workloads tolerantes a interrupciones (CI, batch)
    "spot" = {
      vm_size        = "Standard_D4s_v3"
      autoscale      = true
      min_count      = 0
      max_count      = 10
      priority       = "Spot"
      spot_max_price = -1   # Pagar precio de mercado máximo
      node_taints    = ["kubernetes.azure.com/scalesetpriority=spot:NoSchedule"]
      node_labels    = { "workload" = "spot" }
    }
  }

  # Seguridad
  private_cluster_enabled            = true
  local_account_disabled             = true
  azure_policy_enabled               = true
  defender_enabled                   = true
  key_vault_secrets_provider_enabled = true
  oidc_issuer_enabled                = true
  workload_identity_enabled          = true
  admin_group_object_ids             = [var.aks_admin_group_object_id]

  # Alta disponibilidad
  availability_zones = ["1", "2", "3"]

  # Monitorización
  create_log_analytics_workspace = true
  log_retention_days             = 90

  # ACR
  acr_ids = [data.azurerm_container_registry.main.id]

  # Mantenimiento programado — domingos de 02:00 a 05:00
  maintenance_window_day   = "Sunday"
  maintenance_window_hours = [2, 3, 4]

  tags = {
    environment  = "prod"
    project      = var.project
    managed_by   = "terraform"
    cost_center  = var.cost_center
  }
}

# ── Outputs ───────────────────────────────────────────────────────
output "cluster_name"     { value = module.aks.cluster_name }
output "cluster_fqdn"     { value = module.aks.cluster_fqdn }
output "oidc_issuer_url"  { value = module.aks.oidc_issuer_url }
output "node_rg"          { value = module.aks.node_resource_group }

# Guardar kubeconfig en local (solo para gestión manual - no para CI/CD)
resource "local_sensitive_file" "kubeconfig" {
  count    = var.save_kubeconfig ? 1 : 0
  content  = module.aks.kube_config
  filename = "${path.module}/kubeconfig-${module.aks.cluster_name}"
}

# ── Variables ─────────────────────────────────────────────────────
variable "resource_group_name"      { type = string }
variable "network_resource_group_name" { type = string }
variable "vnet_name"                { type = string }
variable "acr_name"                 { type = string }
variable "project"                  { type = string }
variable "cost_center"              { type = string }
variable "aks_admin_group_object_id" { type = string }
variable "save_kubeconfig" {
  type    = bool
  default = false
}
