# Terraform Module: Azure Kubernetes Service (AKS)

[![CI](https://img.shields.io/github/actions/workflow/status/AsierCaballero/terraform-module-azure-aks/ci.yml?label=CI&logo=github)](https://github.com/AsierCaballero/terraform-module-azure-aks/actions)
[![Terraform](https://img.shields.io/badge/terraform-%3E%3D1.5.0-844EBA?logo=terraform)](https://github.com/hashicorp/terraform)
[![Azurerm](https://img.shields.io/badge/azurerm-%3E%3D3.85%20%3C4.0.0-0078D4?logo=azure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Production-ready Terraform module for deploying Azure Kubernetes Service (AKS) clusters. Supports everything from single-node development clusters to private, multi-AZ enterprise architectures with specialized node pools, Defender, OIDC, and Workload Identity.

## Who this is for

Organizations landing **AKS on Azure** with CAF-minded defaults: private clusters, Workload Identity, Defender, Azure Policy, diagnostics. Aligns with how I deliver enterprise Azure platforms (landing zones, reusable modules, DR).

**Limitations:** bring your own VNet/subnet and identity model; examples are reference configs, not a full CAF enterprise-scale landing zone.

**Engagements:** [Calendly](https://calendly.com/asier-caballero) · [Profile](https://github.com/AsierCaballero)

---

## Features

- **System node pool** with automatic critical-addon tainting and `only_critical_addons_enabled`
- **Additional node pools** for user workloads via the `additional_node_pools` variable — supports autoscaling, taints, labels, spot instances, availability zones, and per-pool subnets
- **Private clusters** with private DNS zone support
- **Azure AD integration** — RBAC managed by Azure AD, local account can be disabled
- **Workload Identity** + OIDC issuer for pod-to-Azure authentication (replaces legacy pod identity)
- **Key Vault Secrets Provider** (Secret Store CSI driver) for mounting secrets as volumes
- **Microsoft Defender for Containers** for threat detection
- **Azure Policy** for Kubernetes (OPA Gatekeeper)
- **Diagnostic settings** shipping API server, audit, controller manager, scheduler, autoscaler, and guard logs to Log Analytics
- **Auto-upgrade** via configurable channels (`patch`, `rapid`, `stable`, `node-image`)
- **Maintenance windows** for scheduled updates
- **AcrPull role assignments** for each specified Azure Container Registry
- **BYO Log Analytics Workspace** or auto-creation

---

## Usage

```hcl
module "aks" {
  source = "github.com/AsierCaballero/terraform-module-azure-aks?ref=v1.0.0"

  cluster_name        = "aks-myapp-prod"
  location            = "westeurope"
  resource_group_name = "rg-myapp"
  environment         = "prod"
  vnet_subnet_id      = azurerm_subnet.aks.id

  # Optional overrides
  kubernetes_version = "1.30"
  sku_tier           = "Standard"
  defender_enabled   = true
}
```

---

## Examples

| Directory | Description |
|-----------|-------------|
| `examples/basic/` | Public cluster, Free tier, single node, minimal config for dev/test |
| `examples/production/` | Private cluster, Standard tier, multi-AZ, specialized node pools, Defender enabled |

---

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.0 |
| azurerm | >= 3.85.0, < 4.0.0 |
| azuread | >= 2.47.0 |

---

## Inputs

### Required

| Variable | Type | Description |
|----------|------|-------------|
| `cluster_name` | `string` | Name of the AKS cluster. Recommended convention: `aks-{project}-{environment}` |
| `location` | `string` | Azure region (e.g. `westeurope`, `eastus`) |
| `resource_group_name` | `string` | Resource group where the cluster is created |
| `environment` | `string` | Environment label: `dev`, `staging`, or `prod` |
| `vnet_subnet_id` | `string` | Subnet ID where nodes are deployed |

### Kubernetes

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `kubernetes_version` | `string` | `null` | Kubernetes version. `null` uses the latest available |
| `dns_prefix` | `string` | `null` | DNS prefix for the API server. `null` defaults to `cluster_name` |
| `sku_tier` | `string` | `"Standard"` | `Free` (no SLA) or `Standard` (99.5% SLA) |
| `automatic_channel_upgrade` | `string` | `"patch"` | Upgrade channel: `none`, `patch`, `rapid`, `stable`, `node-image` |

### System Node Pool

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `system_node_pool_vm_size` | `string` | `"Standard_D2s_v3"` | VM SKU for the system node pool |
| `system_node_pool_node_count` | `number` | `1` | Fixed node count (when autoscale is `false`) |
| `system_node_pool_autoscale` | `bool` | `true` | Enable cluster autoscaler on the system pool |
| `system_node_pool_min_count` | `number` | `1` | Minimum nodes (autoscale) |
| `system_node_pool_max_count` | `number` | `3` | Maximum nodes (autoscale) |
| `system_node_pool_os_disk_size_gb` | `number` | `128` | OS disk size in GB |
| `system_node_pool_node_labels` | `map(string)` | `{}` | Additional node labels for the system pool |

### Additional Node Pools

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `additional_node_pools` | `map(object({...}))` | `{}` | Map of user workload node pools (see schema below) |

Schema for each entry in `additional_node_pools`:

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `vm_size` | `string` | — (required) | VM SKU |
| `node_count` | `number` | `1` | Fixed node count |
| `autoscale` | `bool` | `true` | Enable autoscaler |
| `min_count` | `number` | `1` | Minimum nodes |
| `max_count` | `number` | `5` | Maximum nodes |
| `os_disk_size_gb` | `number` | `128` | OS disk size (GB) |
| `os_disk_type` | `string` | `"Ephemeral"` | OS disk type |
| `os_sku` | `string` | `"Ubuntu"` | OS SKU |
| `max_pods` | `number` | `null` | Max pods per node (`null` inherits cluster default) |
| `vnet_subnet_id` | `string` | `null` | Per-pool subnet (`null` inherits cluster subnet) |
| `pod_subnet_id` | `string` | `null` | Pod subnet for Azure CNI with dynamic pod IPs |
| `node_labels` | `map(string)` | `{}` | Node labels |
| `node_taints` | `list(string)` | `[]` | Node taints (e.g. `["sku=gpu:NoSchedule"]`) |
| `availability_zones` | `list(string)` | `null` | Availability zones (`null` inherits cluster zones) |
| `mode` | `string` | `"User"` | Node pool mode: `User` or `System` |
| `priority` | `string` | `"Regular"` | `Regular` or `Spot` |
| `spot_max_price` | `number` | `-1` | Max price for spot instances (`-1` = pay-as-you-go) |

### Networking

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `pod_subnet_id` | `string` | `null` | Pod subnet ID (Azure CNI with dynamic pod IPs). `null` = pods on node subnet |
| `network_plugin` | `string` | `"azure"` | Network plugin: `azure`, `kubenet`, or `none` |
| `network_policy` | `string` | `"azure"` | Network policy: `azure` or `calico` |
| `outbound_type` | `string` | `"loadBalancer"` | Outbound type: `loadBalancer`, `userDefinedRouting`, `managedNATGateway` |
| `service_cidr` | `string` | `"172.16.0.0/16"` | Service CIDR |
| `dns_service_ip` | `string` | `"172.16.0.10"` | DNS service IP (must be within `service_cidr`) |
| `pod_cidr` | `string` | `"10.244.0.0/16"` | Pod CIDR (kubenet only) |
| `managed_outbound_ip_count` | `number` | `1` | Number of managed outbound public IPs |
| `availability_zones` | `list(string)` | `["1", "2", "3"]` | Availability zones for nodes. `null` = provider decides |
| `max_pods` | `number` | `50` | Maximum pods per node |

### Identity & RBAC

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `identity_type` | `string` | `"SystemAssigned"` | Identity type: `SystemAssigned` or `UserAssigned` |
| `user_assigned_identity_id` | `string` | `null` | User-assigned identity ID (required when `identity_type = "UserAssigned"`) |
| `admin_group_object_ids` | `list(string)` | `[]` | Azure AD group IDs with cluster admin access |
| `local_account_disabled` | `bool` | `true` | Disable local Kubernetes accounts (forces Azure AD auth) |

### Security

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `private_cluster_enabled` | `bool` | `false` | Private cluster (API server not exposed to internet) |
| `private_dns_zone_id` | `string` | `null` | Private DNS zone ID (required for private clusters) |
| `azure_policy_enabled` | `bool` | `true` | Enable Azure Policy for Kubernetes (OPA Gatekeeper) |
| `defender_enabled` | `bool` | `false` | Enable Microsoft Defender for Containers |
| `key_vault_secrets_provider_enabled` | `bool` | `true` | Enable Secret Store CSI driver for Key Vault secrets |
| `oidc_issuer_enabled` | `bool` | `true` | Enable OIDC issuer (required for Workload Identity) |
| `workload_identity_enabled` | `bool` | `true` | Enable Workload Identity (replaces pod identity) |

### Monitoring

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `create_log_analytics_workspace` | `bool` | `true` | Create a new Log Analytics Workspace for the cluster |
| `log_analytics_workspace_id` | `string` | `null` | Existing Log Analytics Workspace ID (used when `create_log_analytics_workspace = false`) |
| `log_retention_days` | `number` | `30` | Log retention in days |

### ACR

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `acr_ids` | `list(string)` | `[]` | IDs of Azure Container Registries to grant AcrPull access |

### Maintenance

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `maintenance_window_day` | `string` | `"Sunday"` | Day for auto-update maintenance window. `null` = no window |
| `maintenance_window_hours` | `list(number)` | `[2, 3, 4]` | Hours for the maintenance window (0–23) |
| `node_resource_group` | `string` | `null` | Node resource group name. `null` = auto-generated |

### Tags

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `tags` | `map(string)` | `{}` | Tags applied to all resources |

---

## Outputs

| Output | Description | Sensitive |
|--------|-------------|-----------|
| `cluster_id` | AKS cluster resource ID | no |
| `cluster_name` | AKS cluster name | no |
| `cluster_fqdn` | API server FQDN | no |
| `cluster_private_fqdn` | Private FQDN (when `private_cluster_enabled = true`) | no |
| `kube_config` | Full kubeconfig | yes |
| `kube_config_host` | API server URL | yes |
| `kube_config_client_certificate` | Client certificate | yes |
| `kube_config_client_key` | Client key | yes |
| `kube_config_cluster_ca_certificate` | Cluster CA certificate | yes |
| `cluster_identity_principal_id` | Cluster identity principal ID (for role assignments) | no |
| `kubelet_identity_object_id` | Kubelet identity object ID (for AcrPull, Key Vault) | no |
| `kubelet_identity_client_id` | Kubelet identity client ID | no |
| `oidc_issuer_url` | OIDC issuer URL (for Workload Identity) | no |
| `node_resource_group` | Node resource group name | no |
| `node_resource_group_id` | Node resource group resource ID | no |
| `network_profile` | Cluster network profile | no |
| `log_analytics_workspace_id` | Log Analytics Workspace ID | no |
| `key_vault_secrets_provider_client_id` | Secret Store CSI addon client ID (for Key Vault access) | no |
| `key_vault_secrets_provider_object_id` | Secret Store CSI addon object ID | no |

---

## Resources Created

| Resource | Count | Purpose |
|----------|-------|---------|
| `azurerm_kubernetes_cluster.main` | 1 | AKS cluster with system node pool |
| `azurerm_kubernetes_cluster_node_pool.additional` | per entry | Additional user workload node pools |
| `azurerm_log_analytics_workspace.main` | 0 or 1 | Log Analytics Workspace (unless BYO is used) |
| `azurerm_monitor_diagnostic_setting.aks` | 0 or 1 | Diagnostic logs for API server, audit, autoscaler, etc. |
| `azurerm_role_assignment.acr_pull` | per ACR | AcrPull role assignments for container registry access |

---

## Development

```bash
# Clone the repository
git clone git@github.com:AsierCaballero/terraform-module-azure-aks.git
cd terraform-module-azure-aks

# Format and validate
terraform fmt
terraform validate

# Run tests (requires a valid Azure subscription)
cd tests
go test -v -timeout 60m
```

See `Makefile` for available targets (fmt, validate, lint, test).

### Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feat/my-change`)
3. Make your changes and run `terraform fmt`
4. Commit with a descriptive message
5. Open a Pull Request

See [CONTRIBUTING.md](CONTRIBUTING.md) for detailed guidelines.
