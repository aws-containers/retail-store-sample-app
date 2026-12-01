#!/bin/bash

echo "=================================="
echo " SHOPOPS - JENKINS ENVIRONMENT"
echo "=================================="

echo ""
echo "1. Java"
java -version

echo ""
echo "2. Jenkins"
sudo systemctl status jenkins --no-pager

echo ""
echo "3. Docker"
docker --version
sudo systemctl status docker --no-pager

echo ""
echo "4. Git"
git --version

echo ""
echo "5. Trivy"
trivy --version

echo ""
echo "6. AWS CLI"
aws --version

echo ""
echo "7. Docker access for Jenkins"
sudo -u jenkins docker ps

echo ""
echo "8. AWS IAM identity"
aws sts get-caller-identity

echo ""
echo "=================================="
echo " VERIFICATION FINISHED"
echo "=================================="
