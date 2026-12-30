# This exmaple deploys a private DNS resolver with an inbound endpoint, two outbound endpoints, forwarding rulesets and rules.

locals {
  inbound_subnet_name   = "subnet-test-resolver-inbound"
  location              = "northeurope"
  outbound2_subnet_name = "subnet-test-resolver-outbound2"
  outbound_subnet_name  = "subnet-test-resolver-outbound"
}

data "azapi_client_config" "current" {}

resource "azapi_resource" "rg" {
  location  = local.location
  name      = "rg-test-resolver-outbound-rules"
  parent_id = "/subscriptions/${data.azapi_client_config.current.subscription_id}"
  type      = "Microsoft.Resources/resourceGroups@2025-04-01"
  body = {
    properties = {}
  }
  response_export_values = []
}

resource "azapi_resource" "vnet" {
  location  = local.location
  name      = "vnet-test-resolver"
  parent_id = azapi_resource.rg.id
  type      = "Microsoft.Network/virtualNetworks@2024-05-01"
  body = {
    properties = {
      addressSpace = {
        addressPrefixes = ["10.0.0.0/16"]
      }
      subnets = [
        {
          name = local.inbound_subnet_name
          properties = {
            addressPrefix = "10.0.0.0/24"
          }
        },
        {
          name = local.outbound_subnet_name
          properties = {
            addressPrefix = "10.0.1.0/24"
          }
        },
        {
          name = local.outbound2_subnet_name
          properties = {
            addressPrefix = "10.0.2.0/24"
          }
        }
      ]
    }
  }
  response_export_values = []
}

module "private_resolver" {
  source = "../../" # Replace source with the following line

  location = local.location
  name     = "resolver"
  #source  = "Azure/avm-res-network-dnsresolver/azurerm"
  parent_id                   = azapi_resource.rg.id
  virtual_network_resource_id = azapi_resource.vnet.id
  enable_telemetry            = var.enable_telemetry
  inbound_endpoints = {
    "inbound1" = {
      name        = "inbound1"
      subnet_name = local.inbound_subnet_name

    }
  }
  outbound_endpoints = {
    "outbound1" = {
      name        = "outbound1"
      subnet_name = local.outbound_subnet_name
      forwarding_ruleset = {
        "ruleset1" = {
          name = "ruleset1"
          rules = {
            "rule1" = {
              name        = "rule1"
              domain_name = "example.com."
              destination_ip_addresses = {
                "10.1.1.1" = "53"
                "10.1.1.2" = "53"
              }
            },
            "rule2" = {
              name        = "rule2"
              domain_name = "example2.com."
              destination_ip_addresses = {
                "10.2.2.2" = "53"
              }
            }
            # The list keeps the DNS servers in the order given here.
            "rule3" = {
              domain_name = "msdcs.example.com."
              target_dns_servers = [
                { ip_address = "10.0.0.10" },
                { ip_address = "10.0.0.9" },
                { ip_address = "10.92.0.100" },
              ]
            }
          }
        }
      }
    }
    "outbound2" = {
      name        = "outbound2"
      subnet_name = local.outbound2_subnet_name
    }
  }
}
