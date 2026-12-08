#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
  echo "Run this script as your regular user, without sudo." >&2
  exit 1
fi

if ! command -v helm >/dev/null 2>&1; then
  sudo snap install --classic helm
fi

echo "Installing helm"
helm version

# create k3d cluster if it does not already exist
if k3d cluster list | awk '$1 == "argocd-cluster" { found = 1 } END { exit !found }'; then
  echo "k3d cluster argocd-cluster already exists"
else
  k3d cluster create argocd-cluster \
    --servers 1 \
    --agents 2 \
    -p "8080:80@loadbalancer"
fi

mkdir -p "$HOME/.kube"
export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"
grep -Fqx 'export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"' "$HOME/.bashrc" ||
  echo 'export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"' >> "$HOME/.bashrc"

k3d kubeconfig get argocd-cluster > "$KUBECONFIG"

if [[ -n "${COREDNS_UPSTREAM_DNS:-}" ]]; then
  DNS_CANDIDATES="$COREDNS_UPSTREAM_DNS"
  if ! printf '%s\n' "$DNS_CANDIDATES" |
    python3 -c 'import ipaddress, sys; [ipaddress.ip_address(address) for address in sys.stdin.read().split()]'; then
    echo "COREDNS_UPSTREAM_DNS must be a whitespace-separated list of IP addresses." >&2
    exit 1
  fi
else
  DEFAULT_INTERFACE="$(ip -4 route get 1.1.1.1 2>/dev/null |
    awk '{ for (i = 1; i <= NF; i++) if ($i == "dev") { print $(i + 1); exit } }' || true)"
  DNS_CANDIDATES=""

  if [[ -n "$DEFAULT_INTERFACE" ]] && command -v resolvectl >/dev/null 2>&1; then
    DNS_CANDIDATES="$(resolvectl dns "$DEFAULT_INTERFACE" 2>/dev/null |
      sed 's/^[^:]*:[[:space:]]*//' |
      tr ' ' '\n' |
      sed '/^[[:space:]]*$/d' || true)"
  fi

  if [[ -z "$DNS_CANDIDATES" ]]; then
    DNS_CANDIDATES="$(awk '$1 == "nameserver" { print $2 }' /etc/resolv.conf)"
  fi
fi

COREDNS_UPSTREAM_DNS="$(printf '%s\n' "$DNS_CANDIDATES" |
  python3 -c '
import ipaddress
import sys

servers = []
for candidate in sys.stdin.read().split():
    try:
        address = ipaddress.ip_address(candidate)
    except ValueError:
        continue
    if address.is_loopback or address.is_link_local or address.is_unspecified:
        continue
    server = str(address) if address.version == 4 else f"[{address}]:53"
    if server not in servers:
        servers.append(server)
print(" ".join(servers))
')"

if [[ -z "$COREDNS_UPSTREAM_DNS" ]]; then
  echo "Could not detect a usable DNS upstream. Set COREDNS_UPSTREAM_DNS to a reachable DNS server IP." >&2
  exit 1
fi
echo "Using CoreDNS upstream DNS: $COREDNS_UPSTREAM_DNS"

COREFILE="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}')"
if ! grep -Eq '^[[:space:]]*forward[[:space:]]+\.[[:space:]]+' <<< "$COREFILE"; then
  echo "Could not find a CoreDNS forward rule; leaving CoreDNS unchanged." >&2
  exit 1
fi

UPDATED_COREFILE="$(printf '%s' "$COREFILE" |
  python3 -c '
import re
import sys

corefile = sys.stdin.read()
upstream = sys.argv[1]
updated, count = re.subn(
    r"(?m)^([ \t]*forward[ \t]+\.[ \t]+).*$",
    lambda match: match.group(1) + upstream,
    corefile,
)
if count == 0:
    raise SystemExit("Could not find a CoreDNS forward rule.")
sys.stdout.write(updated)
' "$COREDNS_UPSTREAM_DNS")"

if [[ "$UPDATED_COREFILE" != "$COREFILE" ]]; then
  COREDNS_PATCH="$(printf '%s' "$UPDATED_COREFILE" |
    python3 -c 'import json, sys; print(json.dumps({"data": {"Corefile": sys.stdin.read()}}))')"
  kubectl -n kube-system patch configmap coredns --type merge -p "$COREDNS_PATCH"
  kubectl -n kube-system rollout restart deployment/coredns
  kubectl -n kube-system rollout status deployment/coredns --timeout=120s
fi

# install argocd
helm repo add argo https://argoproj.github.io/argo-helm --force-update
helm repo update

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install argocd argo/argo-cd \
  --namespace argocd

kubectl create namespace dev --dry-run=client -o yaml | kubectl apply -f -