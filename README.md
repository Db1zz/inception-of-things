## PLAN IS HERE:

Link to download box: https://portal.cloud.hashicorp.com/vagrant/discover/bento/fedora-latest

In the VM, list its configured DNS servers:

```bash
resolvectl dns
```

Set `COREDNS_UPSTREAM_DNS` to a reachable DNS server from that list when running the setup script. For example:

```bash
COREDNS_UPSTREAM_DNS=192.168.2.1 bash ./pt3/scripts/setup-argocd.sh
```
