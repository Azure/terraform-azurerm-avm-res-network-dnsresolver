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
  outbound_endpoints = {
    outbound = {
      subnet_name        = "outbound"
      forwarding_ruleset = { main = { name = "ruleset" } }
    }
  }
}

run "default_notes_stay_the_same" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    lock = { kind = "CanNotDelete" }
  }

  assert {
    condition     = azapi_resource.lock[0].body.properties.notes == "Cannot delete the resource or its child resources." && azapi_resource.lock_rulesets["outbound-ruleset"].body.properties.notes == "Cannot delete the resource or its child resources."
    error_message = "Without notes, a CanNotDelete lock must keep the text of earlier releases."
  }
}

run "default_notes_for_read_only_stay_the_same" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    lock = { kind = "ReadOnly" }
  }

  assert {
    condition     = azapi_resource.lock[0].body.properties.notes == "Cannot delete or modify the resource or its child resources."
    error_message = "Without notes, a ReadOnly lock must keep the text of earlier releases."
  }
}

run "custom_notes_are_used_on_every_lock" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    lock = {
      kind  = "CanNotDelete"
      name  = "keep"
      notes = "Owned by the network team."
    }
  }

  assert {
    condition     = azapi_resource.lock[0].body.properties.notes == "Owned by the network team." && azapi_resource.lock_rulesets["outbound-ruleset"].body.properties.notes == "Owned by the network team."
    error_message = "Custom notes must be set on the resolver lock and on the ruleset locks."
  }
  assert {
    condition     = azapi_resource.lock[0].name == "keep" && azapi_resource.lock[0].body.properties.level == "CanNotDelete"
    error_message = "Notes must not change the lock name or level."
  }
}
