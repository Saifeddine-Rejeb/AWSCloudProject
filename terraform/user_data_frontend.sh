#!/bin/bash
set -e
exec > /var/log/user-data.log 2>&1

# -------------------------------------------------------
# System update & dependencies
# -------------------------------------------------------
apt-get update -y
apt-get install -y git nginx

# -------------------------------------------------------
# Clone repository
# -------------------------------------------------------
cd /home/ubuntu
git clone ${repo_url} app

# -------------------------------------------------------
# Copy pre-built Angular dist to Nginx web root
# -------------------------------------------------------
cp -r app/client/dist/client/browser/* /var/www/html/

# -------------------------------------------------------
# Configure Nginx
# Serve Angular app + proxy /api to ALB
# -------------------------------------------------------
cat > /etc/nginx/sites-available/default << EOF
server {
    listen 80;
    server_name _;

    root /var/www/html;
    index index.html;

    # Proxy API calls to the ALB
    location /api/ {
        proxy_pass http://${alb_dns}/api/;
        proxy_http_version 1.1;
        proxy_set_header Host ${alb_dns};
        proxy_set_header X-Real-IP \$remote_addr;
    }

    # Serve Angular — handle client-side routing
    location / {
        try_files \$uri \$uri/ /index.html;
    }
}
EOF

systemctl restart nginx
systemctl enable nginx

echo "Frontend setup complete" > /home/ubuntu/setup-complete.log