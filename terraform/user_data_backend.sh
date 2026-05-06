#!/bin/bash
set -e
exec > /var/log/user-data.log 2>&1

# -------------------------------------------------------
# System update & dependencies
# -------------------------------------------------------
apt-get update -y
apt-get install -y git curl nginx

# -------------------------------------------------------
# Install Node.js 20
# -------------------------------------------------------
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs

# -------------------------------------------------------
# Install PM2 globally
# -------------------------------------------------------
npm install -g pm2

# -------------------------------------------------------
# Clone repository
# -------------------------------------------------------
cd /home/ubuntu
git clone ${repo_url} app
cd app/backend

# -------------------------------------------------------
# Write .env file — values injected by Terraform
# -------------------------------------------------------
cat > .env << EOF
PORT=3000
USE_JSON_STORAGE=false
DB_HOST=${db_host}
DB_USER=${db_user}
DB_PASSWORD=${db_password}
DB_NAME=${db_name}
EOF

# -------------------------------------------------------
# Install app dependencies
# -------------------------------------------------------
npm install

# -------------------------------------------------------
# Start app with PM2
# -------------------------------------------------------
pm2 start index.js --name "backend"
pm2 startup systemd -u ubuntu --hp /home/ubuntu
pm2 save

# -------------------------------------------------------
# Configure Nginx — reverse proxy to Node on port 3000
# -------------------------------------------------------
cat > /etc/nginx/sites-available/default << EOF
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_cache_bypass \$http_upgrade;
    }
}
EOF

systemctl restart nginx
systemctl enable nginx

echo "Backend setup complete" > /home/ubuntu/setup-complete.log