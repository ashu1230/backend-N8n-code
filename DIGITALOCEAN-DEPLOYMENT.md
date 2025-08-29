# N8N DigitalOcean Deployment Guide

## Overview
DigitalOcean is an excellent choice for deploying N8N due to its simplicity, reliability, and competitive pricing. This guide covers deploying N8N on a DigitalOcean Droplet with proper security and performance configurations.

## Prerequisites
- DigitalOcean account
- Domain name (optional but recommended)
- Basic Linux command line knowledge
- SSH client

## Step 1: Create DigitalOcean Droplet

### 1.1 Choose Droplet Specifications
- **Image**: Ubuntu 22.04 LTS (recommended)
- **Size**: 
  - **Basic**: 2GB RAM, 1 vCPU, 50GB SSD ($12/month) - Good for testing
  - **Standard**: 4GB RAM, 2 vCPU, 80GB SSD ($24/month) - Recommended for production
  - **Premium**: 8GB RAM, 4 vCPU, 160GB SSD ($48/month) - For high workloads
- **Datacenter**: Choose closest to your users
- **Authentication**: SSH key (recommended) or password

### 1.2 Create Droplet
```bash
# Using doctl CLI (optional)
doctl compute droplet create n8n-server \
  --size s-2vcpu-4gb \
  --image ubuntu-22-04-x64 \
  --region nyc1 \
  --ssh-keys your-ssh-key-id
```

## Step 2: Initial Server Setup

### 2.1 Connect to Your Droplet
```bash
ssh root@your-droplet-ip
```

### 2.2 Create Non-Root User
```bash
# Create user
adduser n8n
usermod -aG sudo n8n

# Switch to n8n user
su - n8n
```

### 2.3 Update System
```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget git htop ufw fail2ban
```

### 2.4 Configure Firewall
```bash
# Allow SSH
sudo ufw allow ssh

# Allow HTTP and HTTPS
sudo ufw allow 80
sudo ufw allow 443

# Allow N8N port (optional, if not using reverse proxy)
sudo ufw allow 5678

# Enable firewall
sudo ufw enable
sudo ufw status
```

### 2.5 Install Docker and Docker Compose
```bash
# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Add user to docker group
sudo usermod -aG docker n8n

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Logout and login again for group changes
exit
ssh n8n@your-droplet-ip
```

## Step 3: Deploy N8N with Docker

### 3.1 Create Project Directory
```bash
mkdir ~/n8n-production
cd ~/n8n-production
```

### 3.2 Create Docker Compose File
```yaml
# docker-compose.yml
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:latest
    restart: always
    ports:
      - "127.0.0.1:5678:5678"  # Only accessible locally
    environment:
      # Basic Configuration
      - N8N_HOST=0.0.0.0
      - N8N_PORT=5678
      - N8N_PROTOCOL=https
      
      # CORS Configuration
      - N8N_CORS_ORIGIN=https://yourdomain.com
      - N8N_CORS_CREDENTIALS=true
      - N8N_CORS_METHODS=GET,POST,PUT,DELETE,OPTIONS
      - N8N_CORS_ALLOWED_HEADERS=Content-Type,Authorization,X-Webhook-Token
      
      # Webhook Configuration
      - N8N_WEBHOOK_URL=https://yourdomain.com
      - WEBHOOK_TUNNEL_URL=https://yourdomain.com
      - N8N_WEBHOOK_TIMEOUT=30000
      
      # Security
      - N8N_ENCRYPTION_KEY=your-super-secret-encryption-key-32-chars
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=your-secure-password
      
      # Database Configuration
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=n8n_password
      
      # Performance Settings
      - N8N_EXECUTIONS_PROCESS=main
      - N8N_EXECUTIONS_MODE=regular
      - N8N_QUEUE_BULL_REDIS_HOST=redis
      - N8N_QUEUE_BULL_REDIS_PORT=6379
      - N8N_QUEUE_BULL_REDIS_PASSWORD=redis_password
      
      # Logging
      - N8N_LOG_LEVEL=info
      - N8N_LOG_OUTPUT=console
      
      # Timezone
      - GENERIC_TIMEZONE=UTC
      
    volumes:
      - n8n_data:/home/node/.n8n
      - ./n8n-custom:/home/node/.n8n/custom
    depends_on:
      - postgres
      - redis
    networks:
      - n8n-network
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:5678/healthz"]
      interval: 30s
      timeout: 10s
      retries: 3

  postgres:
    image: postgres:15-alpine
    restart: always
    environment:
      - POSTGRES_DB=n8n
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=n8n_password
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./postgres-init:/docker-entrypoint-initdb.d
    networks:
      - n8n-network
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U n8n -d n8n"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    restart: always
    command: redis-server --requirepass redis_password
    volumes:
      - redis_data:/data
    networks:
      - n8n-network
    healthcheck:
      test: ["CMD", "redis-cli", "--raw", "incr", "ping"]
      interval: 10s
      timeout: 3s
      retries: 5

volumes:
  n8n_data:
    driver: local
  postgres_data:
    driver: local
  redis_data:
    driver: local

networks:
  n8n-network:
    driver: bridge
```

### 3.3 Create Environment File
```bash
# .env
N8N_ENCRYPTION_KEY=your-super-secret-encryption-key-32-chars
N8N_BASIC_AUTH_PASSWORD=your-secure-password
POSTGRES_PASSWORD=n8n_password
REDIS_PASSWORD=redis_password
DOMAIN=yourdomain.com
```

### 3.4 Create Database Initialization Script
```sql
-- postgres-init/01-init.sql
CREATE DATABASE n8n;
CREATE USER n8n WITH ENCRYPTED PASSWORD 'n8n_password';
GRANT ALL PRIVILEGES ON DATABASE n8n TO n8n;
ALTER USER n8n CREATEDB;
```

### 3.5 Start Services
```bash
# Create directories
mkdir -p postgres-init n8n-custom

# Start services
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f n8n
```

## Step 4: Set Up Nginx Reverse Proxy

### 4.1 Install Nginx
```bash
sudo apt install -y nginx certbot python3-certbot-nginx
```

### 4.2 Create Nginx Configuration
```nginx
# /etc/nginx/sites-available/n8n
server {
    listen 80;
    server_name yourdomain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name yourdomain.com;
    
    # SSL Configuration (will be configured by certbot)
    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;
    
    # Security headers
    add_header X-Frame-Options DENY;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    
    # Proxy to N8N
    location / {
        proxy_pass http://127.0.0.1:5678;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # WebSocket support
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        
        # Timeouts
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
        
        # Buffer settings
        proxy_buffering on;
        proxy_buffer_size 4k;
        proxy_buffers 8 4k;
    }
    
    # Health check endpoint
    location /healthz {
        proxy_pass http://127.0.0.1:5678/healthz;
        access_log off;
    }
}
```

### 4.3 Enable Site and Get SSL Certificate
```bash
# Enable site
sudo ln -s /etc/nginx/sites-available/n8n /etc/nginx/sites-enabled/
sudo rm /etc/nginx/sites-enabled/default

# Test configuration
sudo nginx -t

# Get SSL certificate
sudo certbot --nginx -d yourdomain.com

# Reload nginx
sudo systemctl reload nginx
```

## Step 5: Set Up Monitoring and Maintenance

### 5.1 Create Systemd Service for Auto-restart
```bash
sudo tee /etc/systemd/system/n8n-docker.service > /dev/null <<EOF
[Unit]
Description=N8N Docker Compose
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/home/n8n/n8n-production
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF

# Enable and start service
sudo systemctl enable n8n-docker
sudo systemctl start n8n-docker
```

### 5.2 Set Up Log Rotation
```bash
sudo tee /etc/logrotate.d/n8n > /dev/null <<EOF
/home/n8n/n8n-production/logs/*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 644 n8n n8n
    postrotate
        systemctl reload n8n-docker
    endscript
}
EOF
```

### 5.3 Create Backup Script
```bash
# Create backup directory
mkdir -p ~/backups

# Create backup script
cat > ~/backup-n8n.sh << 'EOF'
#!/bin/bash
BACKUP_DIR="$HOME/backups"
DATE=$(date +%Y%m%d_%H%M%S)

# Create backup directory
mkdir -p "$BACKUP_DIR/$DATE"

# Backup database
docker-compose exec -T postgres pg_dump -U n8n n8n > "$BACKUP_DIR/$DATE/database.sql"

# Backup N8N data
docker run --rm -v n8n-production_n8n_data:/data -v "$BACKUP_DIR/$DATE":/backup alpine tar czf /backup/n8n_data.tar.gz -C /data .

# Backup docker-compose and config files
cp docker-compose.yml "$BACKUP_DIR/$DATE/"
cp .env "$BACKUP_DIR/$DATE/"

# Compress backup
cd "$BACKUP_DIR"
tar czf "n8n_backup_$DATE.tar.gz" "$DATE"
rm -rf "$DATE"

# Keep only last 7 backups
ls -t n8n_backup_*.tar.gz | tail -n +8 | xargs -r rm

echo "Backup completed: n8n_backup_$DATE.tar.gz"
EOF

chmod +x ~/backup-n8n.sh
```

### 5.4 Set Up Automated Backups
```bash
# Add to crontab
(crontab -l 2>/dev/null; echo "0 2 * * * $HOME/backup-n8n.sh") | crontab -
```

## Step 6: Performance Optimization

### 6.1 Configure Swap (if needed)
```bash
# Check current swap
free -h

# Create swap if needed (for smaller droplets)
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile

# Make permanent
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

### 6.2 Optimize PostgreSQL
```bash
# Edit postgres configuration
sudo docker exec -it n8n-production_postgres_1 bash

# Inside container, edit postgresql.conf
echo "shared_buffers = 256MB" >> /var/lib/postgresql/data/postgresql.conf
echo "effective_cache_size = 1GB" >> /var/lib/postgresql/data/postgresql.conf
echo "work_mem = 4MB" >> /var/lib/postgresql/data/postgresql.conf

# Restart postgres
exit
docker-compose restart postgres
```

### 6.3 Monitor Performance
```bash
# Install monitoring tools
sudo apt install -y htop iotop nethogs

# Create monitoring script
cat > ~/monitor-n8n.sh << 'EOF'
#!/bin/bash
echo "=== N8N System Status ==="
echo "Date: $(date)"
echo ""

echo "=== Docker Status ==="
docker-compose ps
echo ""

echo "=== System Resources ==="
echo "CPU Usage:"
top -bn1 | grep "Cpu(s)" | awk '{print $2}' | awk -F'%' '{print $1}'
echo ""

echo "Memory Usage:"
free -h
echo ""

echo "Disk Usage:"
df -h
echo ""

echo "=== N8N Logs (last 10 lines) ==="
docker-compose logs --tail=10 n8n
EOF

chmod +x ~/monitor-n8n.sh
```

## Step 7: Security Hardening

### 7.1 Configure Fail2ban
```bash
# Configure fail2ban for SSH
sudo tee /etc/fail2ban/jail.local > /dev/null <<EOF
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
EOF

# Restart fail2ban
sudo systemctl restart fail2ban
```

### 7.2 Regular Security Updates
```bash
# Create update script
cat > ~/update-system.sh << 'EOF'
#!/bin/bash
echo "Updating system packages..."
sudo apt update && sudo apt upgrade -y

echo "Updating Docker images..."
docker-compose pull

echo "Restarting services..."
docker-compose down
docker-compose up -d

echo "System update completed!"
EOF

chmod +x ~/update-system.sh

# Add to crontab (weekly updates)
(crontab -l 2>/dev/null; echo "0 3 * * 0 $HOME/update-system.sh") | crontab -
```

## Step 8: Scaling Considerations

### 8.1 Load Balancer Setup
If you need to scale beyond a single droplet:

1. **Create multiple droplets** with the same configuration
2. **Set up DigitalOcean Load Balancer**:
   - Health check: `/healthz`
   - Forwarding rules: HTTP/80 → HTTP/80, HTTPS/443 → HTTPS/443
   - Algorithm: Round Robin or Least Connections

### 8.2 Database Scaling
For high-traffic scenarios:
1. **Use DigitalOcean Managed PostgreSQL** instead of containerized
2. **Set up read replicas** for read-heavy workloads
3. **Implement connection pooling** with PgBouncer

## Cost Optimization

### Monthly Costs (USD)
- **Basic Droplet**: $12/month (2GB RAM, 1 vCPU)
- **Standard Droplet**: $24/month (4GB RAM, 2 vCPU) - Recommended
- **Premium Droplet**: $48/month (8GB RAM, 4 vCPU)
- **Load Balancer**: $12/month (if needed)
- **Managed Database**: $15/month (if needed)

### Tips to Reduce Costs
1. **Start with Basic Droplet** and scale up as needed
2. **Use containerized databases** initially
3. **Implement proper monitoring** to avoid over-provisioning
4. **Use DigitalOcean's volume snapshots** for backups

## Troubleshooting

### Common Issues

1. **Port 5678 already in use**:
   ```bash
   sudo netstat -tlnp | grep 5678
   sudo lsof -i :5678
   ```

2. **Permission denied errors**:
   ```bash
   sudo chown -R n8n:n8n ~/n8n-production
   ```

3. **Database connection issues**:
   ```bash
   docker-compose logs postgres
   docker-compose exec postgres pg_isready -U n8n -d n8n
   ```

4. **SSL certificate issues**:
   ```bash
   sudo certbot renew --dry-run
   sudo nginx -t
   ```

### Support Resources
- **DigitalOcean Community**: community.digitalocean.com
- **N8N Documentation**: docs.n8n.io
- **N8N GitHub Issues**: github.com/n8n-io/n8n/issues

## Next Steps

1. **Test your deployment** thoroughly
2. **Set up monitoring alerts** for critical issues
3. **Create disaster recovery plan** with regular backups
4. **Document your setup** for team members
5. **Plan for scaling** as your usage grows
6. **Set up CI/CD** for workflow updates

Your N8N instance is now running on DigitalOcean with production-grade configuration, security, and monitoring!
