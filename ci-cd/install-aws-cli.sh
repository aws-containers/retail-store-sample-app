
#!/bin/bash
set -e

echo "=== ShopOps: AWS CLI installation ==="

sudo apt-get update
sudo apt-get install -y curl unzip

cd /tmp

curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
  -o "awscliv2.zip"

unzip -o awscliv2.zip

sudo ./aws/install --update

echo "=== AWS CLI version ==="
aws --version

echo "=== Installation completed ==="
