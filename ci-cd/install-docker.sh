
#!/bin/bash
set -e

echo "=== ShopOps: Docker installation ==="

sudo apt-get update
sudo apt-get install -y docker.io

sudo systemctl enable docker
sudo systemctl start docker

# Allow Jenkins to use Docker
if id jenkins >/dev/null 2>&1; then
    sudo usermod -aG docker jenkins
    sudo systemctl restart jenkins
    echo "Jenkins added to the Docker group."
else
    echo "Jenkins user does not exist yet."
fi

echo "=== Docker version ==="
docker --version

echo "=== Docker service ==="
sudo systemctl status docker --no-pager

echo "=== Installation completed ==="
