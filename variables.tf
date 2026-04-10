# ─────────────────────────────────────────────────────────────────
# variables.tf — Módulo AKS
# Todos los parámetros tienen valores por defecto sensatos para prod
# ─────────────────────────────────────────────────────────────────

# ── Obligatorios ──────────────────────────────────────────────────
variable "cluster_name" {
  type        = string
  description = "Nombre del cluster AKS. Convención recomendada: aks-{proyecto}-{entorno}"
}

variable "location" {
  type        = string
  description = "Región Azure. Ej: westeurope, eastus"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group donde se crea el cluster"
}

variable "environment" {
  type        = string
  description = "Entorno: dev, staging, prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment debe ser dev, staging o prod"
  }
}

variable "vnet_subnet_id" {
  type        = string
  description = "ID de la subnet donde se despliegan los nodos"
}

# ── Kubernetes ────────────────────────────────────────────────────
variable "kubernetes_version" {
  type        = string
  description = "Versión de Kubernetes. Null = última disponible"
  default     = null
}

variable "dns_prefix" {
  type        = string
  description = "Prefijo DNS del API server. Null = usa cluster_name"
  default     = null
}

variable "sku_tier" {
  type        = string
  description = "Free (dev/test) o Standard (producción). Standard incluye SLA 99.9%"
  default     = "Standard"
  validation {
    condition     = contains(["Free", "Standard"], var.sku_tier)
    error_message = "sku_tier debe ser Free o Standard"
  }
}

variable "automatic_channel_upgrade" {
  type        = string
  description = "Canal de auto-upgrade: none, patch, rapid, stable, node-image"
  default     = "patch"
  validation {
    condition     = contains(["none", "patch", "rapid", "stable", "node-image"], var.automatic_channel_upgrade)
    error_message = "Valor no válido para automatic_channel_upgrade"
  }
}

# ── System Node Pool ──────────────────────────────────────────────
variable "system_node_pool_vm_size" {
  type        = string
  description = "VM size para el system node pool"
  default     = "Standard_D2s_v3"
}

variable "system_node_pool_node_count" {
  type        = number
  description = "Número fijo de nodos (cuando autoscale = false)"
  default     = 1
}

variable "system_node_pool_autoscale" {
  type        = bool
  description = "Habilitar autoscaler en el system pool"
  default     = true
}

variable "system_node_pool_min_count" {
  type        = number
  description = "Mínimo de nodos (autoscale)"
  default     = 1
}

variable "system_node_pool_max_count" {
  type        = number
  description = "Máximo de nodos (autoscale)"
  default     = 3
}

variable "system_node_pool_os_disk_size_gb" {
  type        = number
  description = "Tamaño del disco OS en GB"
  default     = 128
}

variable "system_node_pool_node_labels" {
  type        = map(string)
  description = "Labels adicionales para los nodos del system pool"
  default     = {}
}

# ── Additional Node Pools ─────────────────────────────────────────
variable "additional_node_pools" {
  description = "Mapa de node pools adicionales (para workloads de usuario)"
  type = map(object({
    vm_size            = string
    node_count         = optional(number, 1)
    autoscale          = optional(bool, true)
    min_count          = optional(number, 1)
    max_count          = optional(number, 5)
    os_disk_size_gb    = optional(number, 128)
    os_disk_type       = optional(string, "Ephemeral")
    os_sku             = optional(string, "Ubuntu")
    max_pods           = optional(number, null)
    vnet_subnet_id     = optional(string, null)
    pod_subnet_id      = optional(string, null)
    node_labels        = optional(map(string), {})
    node_taints        = optional(list(string), [])
    availability_zones = optional(list(string), null)
    mode               = optional(string, "User")
    priority           = optional(string, "Regular")
    spot_max_price     = optional(number, -1)
  }))
  default = {}
}

# ── Red ───────────────────────────────────────────────────────────
variable "pod_subnet_id" {
  type        = string
  description = "Subnet para pods (Azure CNI with pod subnet). Null = pods en node subnet"
  default     = null
}

variable "network_plugin" {
  type        = string
  description = "Plugin de red: azure (CNI) o kubenet"
  default     = "azure"
  validation {
    condition     = contains(["azure", "kubenet", "none"], var.network_plugin)
    error_message = "network_plugin debe ser azure, kubenet o none"
  }
}

variable "network_policy" {
  type        = string
  description = "Política de red: azure o calico"
  default     = "azure"
}

variable "outbound_type" {
  type        = string
  description = "Tipo de salida: loadBalancer, userDefinedRouting, managedNATGateway"
  default     = "loadBalancer"
}

variable "service_cidr" {
  type        = string
  description = "CIDR para los servicios K8s"
  default     = "172.16.0.0/16"
}

variable "dns_service_ip" {
  type        = string
  description = "IP del DNS de servicios (debe estar en service_cidr)"
  default     = "172.16.0.10"
}

variable "pod_cidr" {
  type        = string
  description = "CIDR para pods (solo kubenet)"
  default     = "10.244.0.0/16"
}

variable "managed_outbound_ip_count" {
  type        = number
  description = "Número de IPs salientes gestionadas por Azure"
  default     = 1
}

variable "availability_zones" {
  type        = list(string)
  description = "Zonas de disponibilidad para los nodos. Null = el proveedor decide"
  default     = ["1", "2", "3"]
}

variable "max_pods" {
  type        = number
  description = "Máximo de pods por nodo"
  default     = 50
}

# ── Identity & RBAC ───────────────────────────────────────────────
variable "identity_type" {
  type        = string
  description = "Tipo de identidad: SystemAssigned o UserAssigned"
  default     = "SystemAssigned"
  validation {
    condition     = contains(["SystemAssigned", "UserAssigned"], var.identity_type)
    error_message = "identity_type debe ser SystemAssigned o UserAssigned"
  }
}

variable "user_assigned_identity_id" {
  type        = string
  description = "ID de la UserAssigned identity (solo cuando identity_type = UserAssigned)"
  default     = null
}

variable "admin_group_object_ids" {
  type        = list(string)
  description = "IDs de grupos de Azure AD con acceso admin al cluster"
  default     = []
}

variable "local_account_disabled" {
  type        = bool
  description = "Deshabilitar cuenta local (fuerza autenticación Azure AD)"
  default     = true
}

# ── Seguridad ─────────────────────────────────────────────────────
variable "private_cluster_enabled" {
  type        = bool
  description = "Cluster privado (API server no expuesto a internet)"
  default     = false
}

variable "private_dns_zone_id" {
  type        = string
  description = "ID de la private DNS zone (solo para private cluster)"
  default     = null
}

variable "azure_policy_enabled" {
  type        = bool
  description = "Habilitar Azure Policy para K8s (OPA Gatekeeper integrado)"
  default     = true
}

variable "defender_enabled" {
  type        = bool
  description = "Habilitar Microsoft Defender for Containers"
  default     = false
}

variable "key_vault_secrets_provider_enabled" {
  type        = bool
  description = "Habilitar Secret Store CSI Driver (monta secretos de Key Vault como volúmenes)"
  default     = true
}

variable "oidc_issuer_enabled" {
  type        = bool
  description = "Habilitar OIDC issuer (necesario para Workload Identity)"
  default     = true
}

variable "workload_identity_enabled" {
  type        = bool
  description = "Habilitar Workload Identity (reemplaza pod identity)"
  default     = true
}

# ── Monitorización ────────────────────────────────────────────────
variable "create_log_analytics_workspace" {
  type        = bool
  description = "Crear un nuevo Log Analytics Workspace para el cluster"
  default     = true
}

variable "log_analytics_workspace_id" {
  type        = string
  description = "ID de un Log Analytics Workspace existente (cuando create_log_analytics_workspace = false)"
  default     = null
}

variable "log_retention_days" {
  type        = number
  description = "Días de retención de logs en Log Analytics"
  default     = 30
}

# ── ACR ───────────────────────────────────────────────────────────
variable "acr_ids" {
  type        = list(string)
  description = "IDs de Azure Container Registries a los que el cluster tiene acceso AcrPull"
  default     = []
}

# ── Mantenimiento ─────────────────────────────────────────────────
variable "maintenance_window_day" {
  type        = string
  description = "Día para actualizaciones automáticas. Null = sin ventana configurada"
  default     = "Sunday"
}

variable "maintenance_window_hours" {
  type        = list(number)
  description = "Horas para la ventana de mantenimiento (0-23)"
  default     = [2, 3, 4]
}

variable "node_resource_group" {
  type        = string
  description = "Nombre del resource group para los recursos de nodos. Null = nombre automático"
  default     = null
}

# ── Tags ──────────────────────────────────────────────────────────
variable "tags" {
  type        = map(string)
  description = "Tags aplicados a todos los recursos"
  default     = {}
}
