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
}

run "list_keeps_the_configured_order" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      outbound = {
        subnet_name = "outbound"
        forwarding_ruleset = {
          first = {
            name = "ruleset"
            rules = {
              ordered = {
                domain_name = "msdcs.example.com."
                target_dns_servers = [
                  { ip_address = "10.0.0.10" },
                  { ip_address = "10.0.0.9", port = 5353 },
                  { ip_address = "10.92.0.100" },
                  { ip_address = "10.91.0.100" },
                ]
              }
            }
          }
        }
      }
    }
  }

  assert {
    condition     = [for server in azapi_resource.forwarding_rule["outbound-ruleset-ordered"].body.properties.targetDnsServers : server.ipAddress] == ["10.0.0.10", "10.0.0.9", "10.92.0.100", "10.91.0.100"]
    error_message = "The DNS servers must be sent in the configured order."
  }
  assert {
    condition     = [for server in azapi_resource.forwarding_rule["outbound-ruleset-ordered"].body.properties.targetDnsServers : server.port] == [53, 5353, 53, 53]
    error_message = "The port must default to 53 and an explicit port must be kept."
  }
}

run "map_input_still_works" {
  command = apply

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      outbound = {
        subnet_name = "outbound"
        forwarding_ruleset = {
          first = {
            name = "ruleset"
            rules = {
              mapped = {
                domain_name = "example.com."
                destination_ip_addresses = {
                  "10.1.1.2" = "5353"
                  "10.1.1.1" = "53"
                }
              }
            }
          }
        }
      }
    }
  }

  assert {
    condition     = jsonencode(azapi_resource.forwarding_rule["outbound-ruleset-mapped"].body.properties.targetDnsServers) == jsonencode([{ ipAddress = "10.1.1.1", port = 53 }, { ipAddress = "10.1.1.2", port = 5353 }])
    error_message = "The map input must send the same request body as before."
  }
}

run "rejects_both_inputs" {
  command = plan

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      outbound = {
        subnet_name = "outbound"
        forwarding_ruleset = {
          first = {
            rules = {
              both = {
                domain_name              = "example.com."
                destination_ip_addresses = { "10.1.1.1" = "53" }
                target_dns_servers       = [{ ip_address = "10.1.1.2" }]
              }
            }
          }
        }
      }
    }
  }

  expect_failures = [var.outbound_endpoints]
}

run "rejects_a_rule_without_dns_servers" {
  command = plan

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      outbound = {
        subnet_name = "outbound"
        forwarding_ruleset = {
          first = {
            rules = {
              none = { domain_name = "example.com." }
            }
          }
        }
      }
    }
  }

  expect_failures = [var.outbound_endpoints]
}

run "rejects_an_invalid_port" {
  command = plan

  providers = {
    azapi     = azapi
    random    = random
    terraform = terraform
  }

  variables {
    outbound_endpoints = {
      outbound = {
        subnet_name = "outbound"
        forwarding_ruleset = {
          first = {
            rules = {
              port = {
                domain_name        = "example.com."
                target_dns_servers = [{ ip_address = "10.1.1.1", port = 70000 }]
              }
            }
          }
        }
      }
    }
  }

  expect_failures = [var.outbound_endpoints]
}
