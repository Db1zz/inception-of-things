#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run this script with sudo: sudo $0" >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Cannot identify the operating system." >&2
  exit 1
fi

. /etc/os-release
if [[ "${ID:-}" != "ubuntu" ]]; then
  echo "This script supports Ubuntu only (detected: ${PRETTY_NAME:-unknown})." >&2
  exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
  echo "systemctl is required to start Docker and K3s services." >&2
  exit 1
fi

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl docker.io
systemctl enable --now docker

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

curl -fsSL https://get.k3s.io -o "$tmpdir/install-k3s.sh"
INSTALL_K3S_EXEC="server" sh "$tmpdir/install-k3s.sh"

curl -fsSL https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh \
  -o "$tmpdir/install-k3d.sh"
bash "$tmpdir/install-k3d.sh"

if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
  usermod -aG docker "$SUDO_USER"
  echo "Added ${SUDO_USER} to the docker group; log out and back in for this to take effect."
  echo "Note: membership in the docker group grants root-equivalent access."
fi

echo "Installed versions:"
k3s --version
k3d version
docker --version
