
#!/bin/bash
set -e

echo "=== ShopOps: Trivy installation ==="

sudo apt-get update
sudo apt-get install -y curl

curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh \
  | sudo sh -s -- -b /usr/local/bin

echo "=== Trivy version ==="
trivy --version

echo "=== Trivy installation completed ==="
