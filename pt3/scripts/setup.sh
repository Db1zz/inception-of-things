# install helm
snap install --classic helm
echo "Installing helm"
helm version

# create k3d cluster
k3d cluster create argocd-cluster \
	--servers 1 \
	--agents 2 \
	-p "8080:80@loadbalancer"

# k3d kubeconfig merge mycluster --kubeconfig-merge-default # merge is no needed here...
mkdir $HOME/.kube
export KUBECONFIG="$HOME/.kube/k3d-argocd-cluster-config.yaml"
echo "export KUBECONFIG=\"$HOME/.kube/k3d-argocd-cluster-config.yaml\"" >> "$HOME/.bashrc"

k3d kubeconfig get argocd-cluster > $KUBECONFIG

# install argocd
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

sudo kubectl create namespace argocd

sudo mkdir ~/.kube

sudo helm upgrade --install argocd argo/argo-cd \
  --namespace argocd
# sudo kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d