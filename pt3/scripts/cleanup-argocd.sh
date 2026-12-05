#!/bin/bash

set -e

CLUSTER_NAME="argocd-cluster"
NAMESPACE="argocd"

echo "Uninstalling Argo CD..."

if helm status argocd -n "$NAMESPACE" &>/dev/null; then
    helm uninstall argocd -n "$NAMESPACE"
    echo "Argo CD uninstalled"
else
    echo "Argo CD Helm release not found"
fi

if kubectl get namespace "$NAMESPACE" &>/dev/null; then
    kubectl delete namespace "$NAMESPACE" --wait=true
    echo "Namespace $NAMESPACE deleted"
fi

if k3d cluster list | grep -q "$CLUSTER_NAME"; then
    k3d cluster delete "$CLUSTER_NAME"
    echo "k3d cluster deleted"
else
    echo "k3d cluster not found"
fi

if [ -f "$KUBECONFIG" ]; then
    rm -f "$KUBECONFIG"
    echo "Kubeconfig removed"
fi

echo "Uninstallation completed!"