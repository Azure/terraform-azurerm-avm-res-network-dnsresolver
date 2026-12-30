# WAF-aligned example

This deploys a private DNS resolver with settings that follow the Azure Well-Architected Framework:

- **Reliability:** every forwarding rule has two target DNS servers. Azure makes the resolver zone redundant in regions with availability zones, so there is no setting for it.
- **Security:** the inbound and outbound endpoints have their own subnets, delegated to `Microsoft.Network/dnsResolvers`.
- **Operational excellence:** a `CanNotDelete` lock protects the resolver and the forwarding ruleset, and all resources have tags.

The example shows module settings. It does not prove that a complete workload meets the framework.
