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

# create k3d cluster
k3d cluster create argocd-cluster \
	--servers 1 \
	--agents 2 \
	-p "8080:80@loadbalancer"

mkdir -p "$HOME/.kube"
export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"
grep -Fqx 'export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"' "$HOME/.bashrc" ||
  echo 'export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"' >> "$HOME/.bashrc"

k3d kubeconfig get argocd-cluster > "$KUBECONFIG"

# install argocd
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

kubectl create namespace argocd

helm upgrade --install argocd argo/argo-cd \
  --namespace argocd

kubectl create namespace dev