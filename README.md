## PLAN IS HERE:

Link to download box: https://portal.cloud.hashicorp.com/vagrant/discover/bento/fedora-latest

The setup script detects the DNS servers configured on the interface used by the VM's default IPv4 route, then updates CoreDNS on every run. To inspect the configured servers:

```bash
resolvectl dns
```

If detection is unavailable or you need to override it, set `COREDNS_UPSTREAM_DNS` to one or more reachable DNS server IPs before running `./p3/scripts/setup-argocd.sh`.
