
#!/bin/bash
set -e

echo "=== ShopOps: kubectl installation ==="

sudo apt-get update
sudo apt-get install -y curl

KUBECTL_VERSION="$(curl -L -s https://dl.k8s.io/release/stable.txt)"

curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"

sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

rm kubectl

echo "=== kubectl version ==="
kubectl version --client

echo "=== Installation completed ==="
