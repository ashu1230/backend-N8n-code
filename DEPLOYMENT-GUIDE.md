# N8N Server Deployment Guide

## Overview
This guide explains how to deploy N8N on various server platforms for production use. N8N is a workflow automation tool that can be deployed on-premises or in the cloud.

## Prerequisites
- Node.js 18+ or Docker
- Basic server administration knowledge
- Domain name (for production)
- SSL certificate (for HTTPS)

## Deployment Options

### 1. Docker Deployment (Recommended)
Docker is the easiest and most reliable way to deploy N8N.

#### Quick Start with Docker Compose
```yaml
# docker-compose.yml
version: '3.8'
services:
  n8n:
    image: n8nio/n8n
    restart: always
    ports:
      - "5678:5678"
    environment:
      - N8N_HOST=0.0.0.0
      - N8N_PORT=5678
      - N8N_PROTOCOL=https
      - N8N_CORS_ORIGIN=https://yourdomain.com
      - N8N_CORS_CREDENTIALS=true
      - N8N_WEBHOOK_URL=https://yourdomain.com
      - WEBHOOK_TUNNEL_URL=https://yourdomain.com
      - N8N_ENCRYPTION_KEY=your-secret-key-here
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=n8n_password
    volumes:
      - n8n_data:/home/node/.n8n
    depends_on:
      - postgres

  postgres:
    image: postgres:15
    restart: always
    environment:
      - POSTGRES_DB=n8n
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=n8n_password
    volumes:
      - postgres_data:/var/lib/postgresql/data

volumes:
  n8n_data:
  postgres_data:
```

#### Deployment Commands
```bash
# Create and start services
docker-compose up -d

# View logs
docker-compose logs -f n8n

# Stop services
docker-compose down
```

### 2. Node.js Direct Deployment

#### Server Setup
```bash
# Install Node.js 18+
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs

# Install N8N globally
sudo npm install -g n8n

# Create N8N user
sudo useradd -m -s /bin/bash n8n
sudo usermod -aG sudo n8n
```

#### Production Environment File
```bash
# /etc/n8n/.env
N8N_HOST=0.0.0.0
N8N_PORT=5678
N8N_PROTOCOL=https
N8N_CORS_ORIGIN=https://yourdomain.com
N8N_CORS_CREDENTIALS=true
N8N_WEBHOOK_URL=https://yourdomain.com
WEBHOOK_TUNNEL_URL=https://yourdomain.com
N8N_ENCRYPTION_KEY=your-secret-key-here

# Database (PostgreSQL recommended for production)
DB_TYPE=postgresdb
DB_POSTGRESDB_HOST=localhost
DB_POSTGRESDB_PORT=5432
DB_POSTGRESDB_DATABASE=n8n
DB_POSTGRESDB_USER=n8n
DB_POSTGRESDB_PASSWORD=n8n_password

# Security
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your-secure-password

# Performance
N8N_EXECUTIONS_PROCESS=main
N8N_EXECUTIONS_MODE=regular
N8N_QUEUE_BULL_REDIS_HOST=localhost
N8N_QUEUE_BULL_REDIS_PORT=6379
```

#### Systemd Service
```ini
# /etc/systemd/system/n8n.service
[Unit]
Description=N8N Workflow Automation
After=network.target postgresql.service

[Service]
Type=simple
User=n8n
WorkingDirectory=/home/n8n
Environment=NODE_ENV=production
EnvironmentFile=/etc/n8n/.env
ExecStart=/usr/bin/n8n start
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

#### Enable and Start Service
```bash
sudo systemctl daemon-reload
sudo systemctl enable n8n
sudo systemctl start n8n
sudo systemctl status n8n
```

### 3. Cloud Platform Deployments

#### AWS EC2
- **Instance Type**: t3.medium or larger
- **Storage**: 20GB+ EBS volume
- **Security Groups**: Open ports 22 (SSH), 80 (HTTP), 443 (HTTPS), 5678 (N8N)
- **Load Balancer**: Application Load Balancer for SSL termination

#### Google Cloud Platform
- **Machine Type**: e2-medium or larger
- **Boot Disk**: 20GB+ standard persistent disk
- **Firewall Rules**: Allow HTTP, HTTPS, and custom port 5678
- **Cloud Load Balancer**: For SSL and load distribution

#### DigitalOcean
- **Droplet Size**: 2GB RAM, 1 vCPU minimum
- **Storage**: 25GB+ SSD
- **Load Balancer**: For SSL termination and high availability

#### Heroku
```bash
# Create Heroku app
heroku create your-n8n-app

# Set environment variables
heroku config:set N8N_HOST=0.0.0.0
heroku config:set N8N_PORT=$PORT
heroku config:set N8N_PROTOCOL=https
heroku config:set N8N_CORS_ORIGIN=https://yourdomain.com
heroku config:set N8N_ENCRYPTION_KEY=your-secret-key

# Deploy
git push heroku main
```

### 4. Reverse Proxy Setup (Nginx)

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

    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;

    # SSL configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512;
    ssl_prefer_server_ciphers off;

    # Proxy to N8N
    location / {
        proxy_pass http://localhost:5678;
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
    }
}
```

### 5. SSL Certificate Setup

#### Let's Encrypt with Certbot
```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx

# Get SSL certificate
sudo certbot --nginx -d yourdomain.com

# Auto-renewal
sudo crontab -e
# Add: 0 12 * * * /usr/bin/certbot renew --quiet
```

## Best Platform Recommendations

### For Small to Medium Scale:
1. **DigitalOcean** - Best balance of price, performance, and ease of use
2. **Linode** - Excellent performance and reliability
3. **Vultr** - Good performance at competitive prices

### For Enterprise/High Scale:
1. **AWS** - Most comprehensive services and scalability
2. **Google Cloud** - Excellent performance and integration
3. **Azure** - Good for Microsoft ecosystem integration

### For Development/Testing:
1. **Heroku** - Easiest deployment, good for prototypes
2. **Railway** - Simple deployment with good free tier
3. **Render** - Easy deployment with automatic SSL

## Security Considerations

1. **Firewall**: Only open necessary ports
2. **Authentication**: Enable basic auth or integrate with SSO
3. **Encryption**: Use strong encryption keys
4. **Updates**: Keep N8N and dependencies updated
5. **Backups**: Regular database and workflow backups
6. **Monitoring**: Set up logging and monitoring

## Monitoring and Maintenance

### Health Checks
```bash
# Check N8N status
curl -f http://localhost:5678/healthz

# Check system resources
htop
df -h
free -h
```

### Backup Strategy
```bash
# Database backup
pg_dump n8n > n8n_backup_$(date +%Y%m%d_%H%M%S).sql

# Workflow backup
cp -r /home/n8n/.n8n/workflows/ /backup/workflows/
```

### Log Management
```bash
# View N8N logs
sudo journalctl -u n8n -f

# Log rotation
sudo logrotate /etc/logrotate.d/n8n
```

## Troubleshooting

### Common Issues:
1. **Port conflicts**: Check if port 5678 is already in use
2. **Permission errors**: Ensure proper file permissions
3. **Database connection**: Verify database credentials and connectivity
4. **CORS issues**: Check CORS configuration in environment variables

### Debug Commands:
```bash
# Check N8N process
ps aux | grep n8n

# Check port usage
netstat -tlnp | grep 5678

# Check service status
sudo systemctl status n8n
```

## Performance Optimization

1. **Database**: Use PostgreSQL with proper indexing
2. **Caching**: Implement Redis for queue management
3. **Scaling**: Use multiple N8N instances with load balancer
4. **Resources**: Monitor CPU, memory, and disk usage

## Next Steps

1. Choose your deployment platform
2. Set up the server environment
3. Configure N8N with production settings
4. Set up SSL and reverse proxy
5. Configure monitoring and backups
6. Test your workflows in production
7. Set up CI/CD for workflow updates

For specific platform deployment instructions, refer to the individual platform guides in this directory.
