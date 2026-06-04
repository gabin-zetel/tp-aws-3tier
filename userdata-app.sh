#!/bin/bash
apt-get update -y
apt-get install -y nginx mariadb-client

# Faire écouter l'application de test sur le port 8080
sed -i 's/listen 80 default_server;/listen 8080 default_server;/' /etc/nginx/sites-available/default
sed -i 's/listen \[::\]:80 default_server;/listen [::]:8080 default_server;/' /etc/nginx/sites-available/default

echo "<h1>Application 3-tiers OK - port 8080</h1>" > /var/www/html/index.html

systemctl restart nginx
