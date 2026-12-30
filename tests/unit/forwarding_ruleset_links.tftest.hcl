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
  target = azapi_resource.outbound_endpoint["first"]
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsResolvers/test/outboundEndpoints/first"
  }
}

override_resource {
  target = azapi_resource.outbound_endpoint["second"]
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsResolvers/test/outboundEndpoints/second"
  }
}

variables {
  location                    = "northeurope"
  name                        = "test"
  parent_id                   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test"
  virtual_network_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
  enable_telemetry            = false
  outbound_endpoints = {
    first = {
      subnet_name        = "outbound1"
      forwarding_ruleset = { main = { name = "ruleset" } }
    }
    second = { subnet_name = "outbound2" }
  }
}

run "one_endpoint_and_no_metadata_by_default" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  override_resource {
    target = azapi_resource.forwarding_ruleset
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsForwardingRulesets/original"
    }
  }

  assert {
    condition     = [for endpoint in azapi_resource.forwarding_ruleset["first-ruleset"].body.properties.dnsResolverOutboundEndpoints : endpoint.id] == [azapi_resource.outbound_endpoint["first"].id]
    error_message = "Without an additional link the ruleset must use only its own outbound endpoint."
  }
  assert {
    condition     = keys(azapi_resource.virtual_network_link_default["first-ruleset"].body.properties) == ["virtualNetwork"]
    error_message = "Without metadata the default link body must stay as in earlier releases."
  }
}

run "adding_the_second_endpoint_keeps_the_ruleset" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  # Only a newly created ruleset would take this ID.
  override_resource {
    target = azapi_resource.forwarding_ruleset
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsForwardingRulesets/replaced"
    }
  }

  variables {
    outbound_endpoints = {
      first = {
        subnet_name = "outbound1"
        forwarding_ruleset = {
          main = {
            name                                                = "ruleset"
            additional_outbound_endpoint_link                   = { outbound_endpoint_key = "second" }
            metadata_for_outbound_endpoint_virtual_network_link = { purpose = "hub" }
          }
        }
      }
      second = { subnet_name = "outbound2" }
    }
  }

  assert {
    condition     = [for endpoint in azapi_resource.forwarding_ruleset["first-ruleset"].body.properties.dnsResolverOutboundEndpoints : endpoint.id] == [azapi_resource.outbound_endpoint["first"].id, azapi_resource.outbound_endpoint["second"].id]
    error_message = "The ruleset must be linked to its own and the additional outbound endpoint."
  }
  assert {
    condition     = endswith(azapi_resource.forwarding_ruleset["first-ruleset"].id, "/original")
    error_message = "Adding the second endpoint must update the ruleset in place."
  }
  assert {
    condition     = azapi_resource.virtual_network_link_default["first-ruleset"].body.properties.metadata.purpose == "hub"
    error_message = "The metadata must be set on the default virtual network link."
  }
}

run "pointing_to_another_endpoint_keeps_the_ruleset" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  override_resource {
    target = azapi_resource.forwarding_ruleset
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsForwardingRulesets/replaced"
    }
  }
  override_resource {
    target = azapi_resource.outbound_endpoint["third"]
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/dnsResolvers/test/outboundEndpoints/third"
    }
  }

  variables {
    outbound_endpoints = {
      first = {
        subnet_name = "outbound1"
        forwarding_ruleset = {
          main = {
            name                              = "ruleset"
            additional_outbound_endpoint_link = { outbound_endpoint_key = "third" }
          }
        }
      }
      second = { subnet_name = "outbound2" }
      third  = { subnet_name = "outbound3" }
    }
  }

  assert {
    condition     = endswith(azapi_resource.forwarding_ruleset["first-ruleset"].id, "/original") && endswith(azapi_resource.forwarding_ruleset["first-ruleset"].body.properties.dnsResolverOutboundEndpoints[1].id, "/third")
    error_message = "A changed additional endpoint must update the ruleset in place."
  }
}

run "linking_the_own_endpoint_adds_no_duplicate" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      first = {
        subnet_name = "outbound1"
        forwarding_ruleset = {
          main = {
            name                              = "ruleset"
            additional_outbound_endpoint_link = { outbound_endpoint_key = "first" }
          }
        }
      }
    }
  }

  assert {
    condition     = length(azapi_resource.forwarding_ruleset["first-ruleset"].body.properties.dnsResolverOutboundEndpoints) == 1
    error_message = "An endpoint must not be linked twice."
  }
}

run "rejects_an_unknown_endpoint_key" {
  command = plan

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      first = {
        subnet_name = "outbound1"
        forwarding_ruleset = {
          main = {
            additional_outbound_endpoint_link = { outbound_endpoint_key = "missing" }
          }
        }
      }
    }
  }

  expect_failures = [var.outbound_endpoints]
}
