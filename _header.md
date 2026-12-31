# terraform-azurerm-avm-res-network-dnsresolver

This is a module for deploying private dns resolver. It can be used to deploy the reosolver, inbound endpoints, outbound endpoints, forwarding rulesets and rules.


> [!IMPORTANT]
> As the overall AVM framework is not GA (generally available) yet - the CI framework and test automation is not fully functional and implemented across all supported languages yet - breaking changes are expected, and additional customer feedback is yet to be gathered and incorporated. Hence, modules **MUST NOT** be published at version `1.0.0` or higher at this time.
> 
> All module **MUST** be published as a pre-release version (e.g., `0.1.0`, `0.1.1`, `0.2.0`, etc.) until the AVM framework becomes GA.
> 
> However, it is important to note that this **DOES NOT** mean that the modules cannot be consumed and utilized. They **CAN** be leveraged in all types of environments (dev, test, prod etc.). Consumers can treat them just like any other IaC module and raise issues or feature requests against them as they learn from the usage of the module. Consumers should also read the release notes for each version, if considering updating to a more recent version of a module to see if there are any considerations or breaking changes etc.

## Features And Notes
- This module deploys a private dns resolver and optional inbound and outbound endpoints.
- It also deploys optional forwarding rulesets and rules for outbound endpoints.
- An existing virtual network with appropriately sized **empty** subnets is required.
- Azure can return resource IDs with different casing than you configured, for example a lowercase resource group name. The module ignores casing-only differences in the virtual network, subnet and endpoint IDs that it sends in request bodies, so they do not cause a replacement. The first plan after the upgrade shows a one-time in-place update of the resolver, endpoints, forwarding rulesets and virtual network links. A change that only alters the casing of link metadata is also ignored. Two values are still compared exactly: `parent_id`, and the `vnet_id` of an additional virtual network link without a `name`, because the default link name is derived from it.
- For information on the Azure Private DNS Resolver service, see [Private DNS Resolver](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview).
- For information on how to configure subnets for the resolver, see [Inbound Endpoints](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview#inbound-endpoints) and [Outbound Endpoints](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview#outbound-endpoints).

## Provider Migration (AzureRM to AzAPI)

This module now creates every Azure resource with the [`azapi`](https://registry.terraform.io/providers/Azure/azapi/latest) provider. The `azurerm` provider is no longer required and is no longer declared.

**What you must do when upgrading.** Remove the `azurerm` provider from the `required_providers` of any configuration that only declared it for this module, and add `Azure/azapi`. The module carries in-module `moved` blocks for every resource it owns, so the existing state is migrated automatically: run `terraform init -upgrade` and then `terraform plan`, and review the plan before applying.

**Breaking input change.** The module now requires `parent_id`, the fully-qualified ARM ID of the existing resource group. Replace `resource_group_name` with the resource group's ID (for example, `azapi_resource.resource_group.id`) in every module call.

> [!IMPORTANT]
> Run the upgrade plan **with refresh enabled** (the default). The state move records only the resource identity; the provider reads the rest of each resource body back from Azure during the refresh. Planning the upgrade with `-refresh=false` can produce spurious replacements.

**Expected upgrade plan.** The upgrade is designed to produce no unintended destroys or replacements. Review in-place updates before applying; they reconcile the API version recorded by the state move and populate exported response values.

Dynamic inbound endpoints never send `privateIpAddress`, and the module does not read the
assigned IP back into the request body, so a new Dynamic endpoint converges after its first
refresh. Only Static endpoints send their configured IP. After the upgrade, an adopted
Dynamic endpoint may plan a one-time in-place update that drops the read-back IP from the
request body; it is not a replacement.

Changing an inbound endpoint's subnet, allocation method or Static IP address replaces that
endpoint, preserving the previous AzureRM lifecycle. The assigned IP of an unchanged Dynamic
endpoint is not a replacement trigger. Replacement can interrupt DNS resolution; review the
plan and update downstream DNS configuration if the assigned address changes.

**Breaking changes.**

- **Output shapes.** All top-level output names are unchanged. `inbound_endpoints`, `outbound_endpoints`, `forwarding_rulesets` and `resource` now return discrete objects assembled from AzAPI attributes and exported response fields rather than complete AzureRM resource objects. Their nested shapes are not backward-compatible. For example, use `inbound_endpoints[key].private_ip_address`, `.private_ip_allocation_method` and `.subnet_id` instead of `inbound_endpoints[key].ip_configurations[0]` fields. Provider-only fields such as `timeouts` are no longer exposed. `inbound_endpoint_ips`, `name` and `resource_id` retain their previous value shapes.
- **`role_assignments[*].skip_service_principal_aad_check`** has no ARM request member. When it is `true` and `principal_type` is unset, the module sends `principalType = "ServicePrincipal"`, as AzureRM did. An explicit `principal_type` wins. A principal that has not finished replicating is retried by `var.retry`, whose default list includes `PrincipalNotFound`.
- **Role assignment replacement.** ARM rejects an in-place change to the principal, the role definition or the delegated identity of a role assignment. Changing `principal_id`, `role_definition_id_or_name` (after it resolves to a role definition ID) or `delegated_managed_identity_resource_id` under an existing key replaces the assignment, and the replacement gets a new derived GUID. Terraform deletes the old assignment before it creates the new one, so access is briefly missing. An assignment adopted from AzureRM keeps its existing GUID on an unchanged upgrade. A `name` that you set is reused by a replacement. Role names are now resolved at the resource group of the DNS resolver, as AzureRM did, so resource-group custom roles resolve.
- **Tags** are now an AzAPI `Optional`/`Computed` attribute. Leaving `var.tags` unset no longer guarantees that tags placed on the resources out of band are removed. Manage tags explicitly if you rely on this module to own them.

**New inputs.** `resource_types`, `ignore_body_changes`, `retry`, `timeouts` and `role_assignments[*].name` are new optional inputs that expose the AzAPI API version, per-resource ignored body paths, retry behaviour, operation timeouts, and a pinned role assignment GUID. All defaults preserve the previous behaviour.

## Local regression checks

Run `avm test unit` for provider-mocked inbound IP request-body tests. Run
`pwsh -File tests\unit\Test-InboundEndpointPlans.ps1` for offline lifecycle plans with
the real AzAPI provider. The latter uses synthetic AzAPI state, including a fresh Dynamic
create followed by a refresh that returns the assigned IP. Neither suite proves AzureRM-to-AzAPI state conversion or
live Azure behavior; those require a separately authorized upgrade-path test.

## Feedback
- Your feedback is welcome! Please raise an issue or feature request on the module's GitHub repository.
