# ─────────────────────────────────────────────────────────────────
# Terraform Module: Azure Kubernetes Service (AKS)
# Uso: ver examples/ para configuraciones típicas
# ─────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = ">= 3.85.0, < 4.0.0" }
    azuread = { source = "hashicorp/azuread", version = ">= 2.47.0" }
  }
}

# ── Datos del entorno actual ──────────────────────────────────────
data "azurerm_subscription" "current" {}
data "azurerm_client_config" "current" {}

# ── Log Analytics Workspace (para monitorización del cluster) ────
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.create_log_analytics_workspace ? 1 : 0
  name                = "law-${var.cluster_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = var.tags
}

locals {
  log_analytics_workspace_id = var.create_log_analytics_workspace ? (
    azurerm_log_analytics_workspace.main[0].id
  ) : var.log_analytics_workspace_id
}

# ── Cluster AKS ───────────────────────────────────────────────────
resource "azurerm_kubernetes_cluster" "main" {
  name                              = var.cluster_name
  location                          = var.location
  resource_group_name               = var.resource_group_name
  dns_prefix                        = var.dns_prefix != null ? var.dns_prefix : var.cluster_name
  kubernetes_version                = var.kubernetes_version
  private_cluster_enabled           = var.private_cluster_enabled
  private_dns_zone_id               = var.private_cluster_enabled ? var.private_dns_zone_id : null
  azure_policy_enabled              = var.azure_policy_enabled
  oidc_issuer_enabled               = var.oidc_issuer_enabled
  workload_identity_enabled         = var.workload_identity_enabled
  local_account_disabled            = var.local_account_disabled
  role_based_access_control_enabled = true
  node_resource_group               = var.node_resource_group != null ? var.node_resource_group : "rg-${var.cluster_name}-nodes"
  sku_tier                          = var.sku_tier

  # ── System node pool (solo cargas críticas: kube-system, etc.) ──
  default_node_pool {
    name                         = "system"
    vm_size                      = var.system_node_pool_vm_size
    node_count                   = var.system_node_pool_autoscale ? null : var.system_node_pool_node_count
    min_count                    = var.system_node_pool_autoscale ? var.system_node_pool_min_count : null
    max_count                    = var.system_node_pool_autoscale ? var.system_node_pool_max_count : null
    enable_auto_scaling          = var.system_node_pool_autoscale
    vnet_subnet_id               = var.vnet_subnet_id
    pod_subnet_id                = var.pod_subnet_id
    only_critical_addons_enabled = true
    os_disk_size_gb              = var.system_node_pool_os_disk_size_gb
    os_disk_type                 = "Ephemeral"
    max_pods                     = var.max_pods
    zones                        = var.availability_zones
    type                         = "VirtualMachineScaleSets"
    temporary_name_for_rotation  = "systemtmp"

    upgrade_settings {
      max_surge = "33%"
    }

    node_labels = merge({
      "nodepool-type" = "system"
      "environment"   = var.environment
    }, var.system_node_pool_node_labels)
  }

  # ── Identity ──────────────────────────────────────────────────────
  identity {
    type         = var.identity_type
    identity_ids = var.identity_type == "UserAssigned" ? [var.user_assigned_identity_id] : null
  }

  # ── Red ───────────────────────────────────────────────────────────
  network_profile {
    network_plugin      = var.network_plugin
    network_policy      = var.network_policy
    load_balancer_sku   = "standard"
    outbound_type       = var.outbound_type
    service_cidr        = var.service_cidr
    dns_service_ip      = var.dns_service_ip
    pod_cidr            = var.network_plugin == "kubenet" ? var.pod_cidr : null

    dynamic "load_balancer_profile" {
      for_each = var.outbound_type == "loadBalancer" ? [1] : []
      content {
        managed_outbound_ip_count = var.managed_outbound_ip_count
        idle_timeout_in_minutes   = 30
      }
    }
  }

  # ── Azure Active Directory ─────────────────────────────────────────
  azure_active_directory_role_based_access_control {
    managed                = true
    azure_rbac_enabled     = true
    admin_group_object_ids = var.admin_group_object_ids
    tenant_id              = data.azurerm_client_config.current.tenant_id
  }

  # ── Add-ons ────────────────────────────────────────────────────────
  dynamic "oms_agent" {
    for_each = local.log_analytics_workspace_id != null ? [1] : []
    content {
      log_analytics_workspace_id      = local.log_analytics_workspace_id
      msi_auth_for_monitoring_enabled = true
    }
  }

  dynamic "key_vault_secrets_provider" {
    for_each = var.key_vault_secrets_provider_enabled ? [1] : []
    content {
      secret_rotation_enabled  = true
      secret_rotation_interval = "2m"
    }
  }

  dynamic "microsoft_defender" {
    for_each = var.defender_enabled ? [1] : []
    content {
      log_analytics_workspace_id = local.log_analytics_workspace_id
    }
  }

  # ── Mantenimiento programado ───────────────────────────────────────
  dynamic "maintenance_window" {
    for_each = var.maintenance_window_day != null ? [1] : []
    content {
      allowed {
        day   = var.maintenance_window_day
        hours = var.maintenance_window_hours
      }
    }
  }

  # ── Auto-upgrade ──────────────────────────────────────────────────
  automatic_channel_upgrade = var.automatic_channel_upgrade

  lifecycle {
    ignore_changes = [
      # El autoscaler cambia esto, Terraform no debe revertirlo
      default_node_pool[0].node_count,
      # Los upgrades de K8s se gestionan aparte
      kubernetes_version,
      # Tags que Azure añade automáticamente
      tags["aks-managed-createOperationID"],
    ]
  }

  tags = var.tags
}

# ── Node pools adicionales (workloads de usuario) ────────────────
resource "azurerm_kubernetes_cluster_node_pool" "additional" {
  for_each = var.additional_node_pools

  name                  = each.key
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = each.value.vm_size
  node_count            = each.value.autoscale ? null : each.value.node_count
  min_count             = each.value.autoscale ? each.value.min_count : null
  max_count             = each.value.autoscale ? each.value.max_count : null
  enable_auto_scaling   = each.value.autoscale
  vnet_subnet_id        = coalesce(each.value.vnet_subnet_id, var.vnet_subnet_id)
  pod_subnet_id         = each.value.pod_subnet_id
  os_disk_type          = each.value.os_disk_type
  os_disk_size_gb       = each.value.os_disk_size_gb
  os_sku                = each.value.os_sku
  max_pods              = coalesce(each.value.max_pods, var.max_pods)
  node_labels           = merge({ "nodepool-type" = "user", "environment" = var.environment }, each.value.node_labels)
  node_taints           = each.value.node_taints
  zones                 = coalesce(each.value.availability_zones, var.availability_zones)
  mode                  = each.value.mode
  priority              = each.value.priority
  spot_max_price        = each.value.priority == "Spot" ? each.value.spot_max_price : null
  eviction_policy       = each.value.priority == "Spot" ? "Delete" : null

  upgrade_settings {
    max_surge = "33%"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [node_count]
  }
}

# ── ACR pull (dar permiso al kubelet para hacer pull de imágenes) ─
resource "azurerm_role_assignment" "acr_pull" {
  for_each = toset(var.acr_ids)

  scope                = each.value
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

# ── Diagnósticos al Log Analytics ────────────────────────────────
resource "azurerm_monitor_diagnostic_setting" "aks" {
  count                      = local.log_analytics_workspace_id != null ? 1 : 0
  name                       = "diag-${var.cluster_name}"
  target_resource_id         = azurerm_kubernetes_cluster.main.id
  log_analytics_workspace_id = local.log_analytics_workspace_id

  enabled_log { category = "kube-apiserver" }
  enabled_log { category = "kube-controller-manager" }
  enabled_log { category = "kube-scheduler" }
  enabled_log { category = "kube-audit" }
  enabled_log { category = "kube-audit-admin" }
  enabled_log { category = "guard" }
  enabled_log { category = "cluster-autoscaler" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
