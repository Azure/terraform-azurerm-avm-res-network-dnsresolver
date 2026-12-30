locals {
  inbound_subnet_name  = "snet-inbound"
  location             = "northeurope"
  outbound_subnet_name = "snet-outbound"
  tags = {
    environment = "production"
    workload    = "dns"
  }
}

data "azapi_client_config" "current" {}

module "naming" {
  source  = "Azure/avm-utl-naming/azure"
  version = "0.3.0"
}

resource "azapi_resource" "rg" {
  location  = local.location
  name      = module.naming.resource_group.name_unique
  parent_id = "/subscriptions/${data.azapi_client_config.current.subscription_id}"
  type      = "Microsoft.Resources/resourceGroups@2025-04-01"
  body = {
    properties = {}
  }
  response_export_values = []
  tags                   = local.tags
}

resource "azapi_resource" "vnet" {
  location  = local.location
  name      = module.naming.virtual_network.name_unique
  parent_id = azapi_resource.rg.id
  type      = "Microsoft.Network/virtualNetworks@2024-05-01"
  body = {
    properties = {
      addressSpace = {
        addressPrefixes = ["10.0.0.0/24"]
      }
      subnets = [
        {
          name = local.inbound_subnet_name
          properties = {
            addressPrefix = "10.0.0.0/28"
            delegations = [
              {
                name = "dnsResolvers"
                properties = {
                  serviceName = "Microsoft.Network/dnsResolvers"
                }
              }
            ]
          }
        },
        {
          name = local.outbound_subnet_name
          properties = {
            addressPrefix = "10.0.0.16/28"
            delegations = [
              {
                name = "dnsResolvers"
                properties = {
                  serviceName = "Microsoft.Network/dnsResolvers"
                }
              }
            ]
          }
        }
      ]
    }
  }
  response_export_values = []
  tags                   = local.tags
}

module "private_resolver" {
  source = "../../"

  location                    = local.location
  name                        = "dnspr-waf-aligned"
  parent_id                   = azapi_resource.rg.id
  virtual_network_resource_id = azapi_resource.vnet.id
  enable_telemetry            = var.enable_telemetry
  inbound_endpoints = {
    inbound = {
      name        = "in-waf-aligned"
      subnet_name = local.inbound_subnet_name
    }
  }
  lock = {
    kind = "CanNotDelete"
  }
  outbound_endpoints = {
    outbound = {
      name        = "out-waf-aligned"
      subnet_name = local.outbound_subnet_name
      forwarding_ruleset = {
        main = {
          name = "dnsfrs-waf-aligned"
          rules = {
            corp = {
              domain_name = "corp.example.com."
              destination_ip_addresses = {
                "10.1.0.4" = "53"
                "10.1.0.5" = "53"
              }
            }
          }
        }
      }
    }
  }
  tags = local.tags
}
