# Terraform Module: Azure Kubernetes Service (AKS)

Módulo Terraform para desplegar clusters AKS listos para producción. Cubre desde clusters de desarrollo (1 nodo, free tier) hasta arquitecturas enterprise (privado, multizona, node pools especializados, Defender, OIDC).

## Uso básico

```hcl
module "aks" {
  source = "github.com/asier-caballero/terraform-module-azure-aks?ref=v1.0.0"

  cluster_name        = "aks-myapp-prod"
  location            = "westeurope"
  resource_group_name = "rg-myapp"
  environment         = "prod"
  vnet_subnet_id      = azurerm_subnet.aks.id
}
```

## Recursos creados

- `azurerm_kubernetes_cluster` — Cluster AKS con system node pool
- `azurerm_kubernetes_cluster_node_pool` — Node pools adicionales (uno por entrada en `additional_node_pools`)
- `azurerm_log_analytics_workspace` — Workspace para logs (opcional)
- `azurerm_monitor_diagnostic_setting` — Diagnósticos del API server, audit, autoscaler
- `azurerm_role_assignment` — AcrPull en cada ACR especificado

## Inputs

Ver `variables.tf` para la lista completa con descripciones y defaults.

| Variable | Requerida | Default | Descripción |
|----------|-----------|---------|-------------|
| cluster_name | ✅ | — | Nombre del cluster |
| location | ✅ | — | Región Azure |
| resource_group_name | ✅ | — | Resource group |
| environment | ✅ | — | dev / staging / prod |
| vnet_subnet_id | ✅ | — | Subnet para nodos |
| kubernetes_version | | null | Versión K8s. Null = última |
| sku_tier | | Standard | Free o Standard (SLA) |
| private_cluster_enabled | | false | API server privado |
| defender_enabled | | false | Microsoft Defender |

## Outputs

Ver `outputs.tf` para la lista completa.

| Output | Descripción |
|--------|-------------|
| cluster_id | ID del cluster |
| cluster_name | Nombre del cluster |
| kube_config | kubeconfig (sensitive) |
| oidc_issuer_url | URL del OIDC issuer para Workload Identity |
| kubelet_identity_object_id | Object ID para asignar roles (AcrPull, Key Vault) |

## Ejemplos

- `examples/basic/` — Dev/test: cluster público, free tier, 1 nodo
- `examples/production/` — Producción: privado, Standard, multizona, node pools especializados, Defender

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.0 |
| azurerm | >= 3.85, < 4.0 |
