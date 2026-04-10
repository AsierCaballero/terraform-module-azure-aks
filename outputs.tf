# ─────────────────────────────────────────────────────────────────
# outputs.tf — Módulo AKS
# ─────────────────────────────────────────────────────────────────

output "cluster_id" {
  description = "ID del cluster AKS"
  value       = azurerm_kubernetes_cluster.main.id
}

output "cluster_name" {
  description = "Nombre del cluster AKS"
  value       = azurerm_kubernetes_cluster.main.name
}

output "cluster_fqdn" {
  description = "FQDN del API server"
  value       = azurerm_kubernetes_cluster.main.fqdn
}

output "cluster_private_fqdn" {
  description = "FQDN privado (cuando private_cluster_enabled = true)"
  value       = azurerm_kubernetes_cluster.main.private_fqdn
}

output "kube_config" {
  description = "kubeconfig completo para conectarse al cluster"
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "kube_config_host" {
  description = "URL del API server"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].host
  sensitive   = true
}

output "kube_config_client_certificate" {
  description = "Certificado de cliente"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].client_certificate
  sensitive   = true
}

output "kube_config_client_key" {
  description = "Clave de cliente"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].client_key
  sensitive   = true
}

output "kube_config_cluster_ca_certificate" {
  description = "CA del cluster"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].cluster_ca_certificate
  sensitive   = true
}

# ── Identity ──────────────────────────────────────────────────────
output "cluster_identity_principal_id" {
  description = "Principal ID de la identidad del cluster (para asignar roles)"
  value       = azurerm_kubernetes_cluster.main.identity[0].principal_id
}

output "kubelet_identity_object_id" {
  description = "Object ID de la kubelet identity (para asignar roles como AcrPull)"
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

output "kubelet_identity_client_id" {
  description = "Client ID de la kubelet identity"
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].client_id
}

output "oidc_issuer_url" {
  description = "URL del OIDC issuer (para Workload Identity)"
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
}

# ── Node pools ────────────────────────────────────────────────────
output "node_resource_group" {
  description = "Resource group donde Azure crea los recursos de los nodos (VMs, discos, etc.)"
  value       = azurerm_kubernetes_cluster.main.node_resource_group
}

output "node_resource_group_id" {
  description = "ID del resource group de nodos"
  value       = azurerm_kubernetes_cluster.main.node_resource_group_id
}

# ── Red ───────────────────────────────────────────────────────────
output "network_profile" {
  description = "Perfil de red del cluster"
  value       = azurerm_kubernetes_cluster.main.network_profile
}

# ── Log Analytics ─────────────────────────────────────────────────
output "log_analytics_workspace_id" {
  description = "ID del Log Analytics Workspace (creado o existente)"
  value       = local.log_analytics_workspace_id
}

# ── Key Vault Secrets Provider ─────────────────────────────────────
output "key_vault_secrets_provider_client_id" {
  description = "Client ID del addon Secret Store CSI (para dar acceso a Key Vaults)"
  value       = var.key_vault_secrets_provider_enabled ? (
    azurerm_kubernetes_cluster.main.key_vault_secrets_provider[0].secret_identity[0].client_id
  ) : null
}

output "key_vault_secrets_provider_object_id" {
  description = "Object ID del addon Secret Store CSI"
  value       = var.key_vault_secrets_provider_enabled ? (
    azurerm_kubernetes_cluster.main.key_vault_secrets_provider[0].secret_identity[0].object_id
  ) : null
}
