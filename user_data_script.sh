#!/bin/bash
sudo dnf upgrade --refresh -y
sudo dnf install -y httpd jq
sudo systemctl enable --now httpd
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
PRIVATE_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/local-ipv4)
echo "This message was generated on instance $INSTANCE_ID with the following IP: $PRIVATE_IP" | sudo tee /var/www/html/index.html
