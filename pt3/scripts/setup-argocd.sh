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

COREDNS_UPSTREAM_DNS="${COREDNS_UPSTREAM_DNS:-192.168.2.1}"
COREFILE="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}')"
OLD_FORWARD='forward . /etc/resolv.conf'
NEW_FORWARD="forward . $COREDNS_UPSTREAM_DNS"

if [[ "$COREFILE" == *"$OLD_FORWARD"* ]]; then
  UPDATED_COREFILE="$(printf '%s\n' "$COREFILE" |
    sed "s|forward \\. /etc/resolv\\.conf|$NEW_FORWARD|g")"
  COREDNS_PATCH="$(printf '%s' "$UPDATED_COREFILE" |
    python3 -c 'import json, sys; print(json.dumps({"data": {"Corefile": sys.stdin.read()}}))')"
  kubectl -n kube-system patch configmap coredns --type merge -p "$COREDNS_PATCH"
  kubectl -n kube-system rollout restart deployment/coredns
  kubectl -n kube-system rollout status deployment/coredns --timeout=120s
elif [[ "$COREFILE" != *"$NEW_FORWARD"* ]]; then
  echo "Could not find the expected CoreDNS forward rule; leaving CoreDNS unchanged." >&2
  exit 1
fi

# install argocd
helm repo add argo https://argoproj.github.io/argo-helm --force-update
helm repo update

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install argocd argo/argo-cd \
  --namespace argocd

kubectl create namespace dev --dry-run=client -o yaml | kubectl apply -f -