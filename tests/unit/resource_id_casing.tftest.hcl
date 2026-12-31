mock_provider "azapi" {}

mock_provider "random" {}

mock_provider "terraform" {}

override_resource {
  target = azapi_resource.this
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsResolvers/test"
  }
}

override_resource {
  target = azapi_resource.outbound_endpoint
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsResolvers/test/outboundEndpoints/outbound"
  }
}

override_resource {
  target = azapi_resource.forwarding_ruleset
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsForwardingRulesets/ruleset"
  }
}

variables {
  location                    = "northeurope"
  name                        = "test"
  parent_id                   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test"
  virtual_network_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
  enable_telemetry            = false
  inbound_endpoints = {
    inbound = { subnet_name = "inbound" }
  }
  outbound_endpoints = {
    outbound = {
      subnet_name = "outbound"
      forwarding_ruleset = {
        first = {
          name = "ruleset"
          additional_virtual_network_links = {
            spoke = {
              vnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/spoke"
            }
          }
        }
      }
    }
  }
}

run "resources_with_resource_ids_ignore_casing" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  assert {
    condition     = azapi_resource.this.ignore_casing
    error_message = "The resolver must ignore casing-only differences in the virtual network ID."
  }
  assert {
    condition     = azapi_resource.inbound_endpoint["inbound"].ignore_casing && azapi_resource.outbound_endpoint["outbound"].ignore_casing
    error_message = "Endpoints must ignore casing-only differences in the subnet ID."
  }
  assert {
    condition     = azapi_resource.forwarding_ruleset["outbound-ruleset"].ignore_casing
    error_message = "Forwarding rulesets must ignore casing-only differences in the outbound endpoint ID."
  }
  assert {
    condition     = azapi_resource.virtual_network_link_default["outbound-ruleset"].ignore_casing && azapi_resource.virtual_network_link_additional["outbound-ruleset-spoke"].ignore_casing
    error_message = "Virtual network links must ignore casing-only differences in the virtual network ID."
  }
}
