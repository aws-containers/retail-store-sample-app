#!/bin/bash
set -ex

# 2 GB swap so builds do not run out of memory on a t3.small
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile

dnf update -y
dnf install -y java-17-amazon-corretto-headless git docker
systemctl enable --now docker

wget -O /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
dnf install -y jenkins
usermod -aG docker jenkins

KUBE_VERSION=$(curl -Ls https://dl.k8s.io/release/stable.txt)
curl -LO https://dl.k8s.io/release/$KUBE_VERSION/bin/linux/amd64/kubectl
install -m 0755 kubectl /usr/local/bin/kubectl

curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin

systemctl enable --now jenkins