# N8N Docker Deployment Guide

## Overview
Docker is the recommended way to deploy N8N as it provides consistency across environments, easy updates, and simplified management.

## Prerequisites
- Docker Engine 20.10+
- Docker Compose 2.0+
- At least 2GB RAM available
- 10GB+ disk space

## Quick Start

### 1. Create Project Directory
```bash
mkdir n8n-production
cd n8n-production
```

### 2. Create Docker Compose File
```yaml
# docker-compose.yml
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:latest
    restart: always
    ports:
      - "5678:5678"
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
      - POSTGRES_NON_ROOT_USER=n8n
      - POSTGRES_NON_ROOT_PASSWORD=n8n_password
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

  nginx:
    image: nginx:alpine
    restart: always
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./nginx/sites-available:/etc/nginx/sites-available:ro
      - ./nginx/sites-enabled:/etc/nginx/sites-enabled:ro
      - ./ssl:/etc/nginx/ssl:ro
    depends_on:
      - n8n
    networks:
      - n8n-network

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

### 3. Create Environment File
```bash
# .env
N8N_ENCRYPTION_KEY=your-super-secret-encryption-key-32-chars
N8N_BASIC_AUTH_PASSWORD=your-secure-password
POSTGRES_PASSWORD=n8n_password
REDIS_PASSWORD=redis_password
DOMAIN=yourdomain.com
```

### 4. Create Nginx Configuration
```bash
mkdir -p nginx/sites-available nginx/sites-enabled ssl
```

```nginx
# nginx/nginx.conf
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log warn;
pid /var/run/nginx.pid;

events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;
    
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';
    
    access_log /var/log/nginx/access.log main;
    
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
    
    # Gzip compression
    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_proxied any;
    gzip_comp_level 6;
    gzip_types
        text/plain
        text/css
        text/xml
        text/javascript
        application/json
        application/javascript
        application/xml+rss
        application/atom+xml
        image/svg+xml;
    
    include /etc/nginx/sites-enabled/*;
}
```

```nginx
# nginx/sites-available/n8n
server {
    listen 80;
    server_name yourdomain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name yourdomain.com;
    
    # SSL Configuration
    ssl_certificate /etc/nginx/ssl/fullchain.pem;
    ssl_certificate_key /etc/nginx/ssl/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512;
    ssl_prefer_server_ciphers off;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 10m;
    
    # Security headers
    add_header X-Frame-Options DENY;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    
    # Proxy to N8N
    location / {
        proxy_pass http://n8n:5678;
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
        proxy_pass http://n8n:5678/healthz;
        access_log off;
    }
}
```

### 5. Create SSL Certificates
```bash
# Install certbot
sudo apt install certbot

# Get SSL certificate
sudo certbot certonly --standalone -d yourdomain.com

# Copy certificates to nginx ssl directory
sudo cp /etc/letsencrypt/live/yourdomain.com/fullchain.pem ./ssl/
sudo cp /etc/letsencrypt/live/yourdomain.com/privkey.pem ./ssl/

# Set proper permissions
sudo chown -R 101:101 ./ssl/
```

### 6. Create Database Initialization Script
```sql
-- postgres-init/01-init.sql
CREATE DATABASE n8n;
CREATE USER n8n WITH ENCRYPTED PASSWORD 'n8n_password';
GRANT ALL PRIVILEGES ON DATABASE n8n TO n8n;
ALTER USER n8n CREATEDB;
```

### 7. Create Custom N8N Configuration
```bash
mkdir -p n8n-custom
```

```javascript
// n8n-custom/custom.js
module.exports = {
    // Custom configurations
    customizations: {
        // Add your custom logic here
    }
};
```

## Deployment Commands

### Start Services
```bash
# Build and start all services
docker-compose up -d

# View logs
docker-compose logs -f

# View specific service logs
docker-compose logs -f n8n
```

### Stop Services
```bash
# Stop all services
docker-compose down

# Stop and remove volumes (WARNING: This will delete all data)
docker-compose down -v
```

### Update N8N
```bash
# Pull latest image
docker-compose pull n8n

# Restart N8N service
docker-compose restart n8n
```

### Backup and Restore
```bash
# Backup database
docker-compose exec postgres pg_dump -U n8n n8n > backup_$(date +%Y%m%d_%H%M%S).sql

# Backup N8N data
docker run --rm -v n8n-production_n8n_data:/data -v $(pwd):/backup alpine tar czf /backup/n8n_data_$(date +%Y%m%d_%H%M%S).tar.gz -C /data .

# Restore database
docker-compose exec -T postgres psql -U n8n n8n < backup_file.sql

# Restore N8N data
docker run --rm -v n8n-production_n8n_data:/data -v $(pwd):/backup alpine tar xzf /backup/n8n_data_file.tar.gz -C /data
```

## Monitoring and Maintenance

### Health Checks
```bash
# Check all services health
docker-compose ps

# Check N8N health
curl -f https://yourdomain.com/healthz

# Check database connection
docker-compose exec postgres pg_isready -U n8n -d n8n
```

### Resource Usage
```bash
# View resource usage
docker stats

# View disk usage
docker system df
```

### Log Management
```bash
# View recent logs
docker-compose logs --tail=100 n8n

# Follow logs in real-time
docker-compose logs -f n8n

# Export logs to file
docker-compose logs n8n > n8n_logs_$(date +%Y%m%d_%H%M%S).log
```

## Scaling and Performance

### Horizontal Scaling
```yaml
# Add to docker-compose.yml
  n8n-worker:
    image: n8nio/n8n:latest
    restart: always
    environment:
      - N8N_EXECUTIONS_PROCESS=worker
      - N8N_EXECUTIONS_MODE=worker
      # ... other environment variables
    volumes:
      - n8n_data:/home/node/.n8n
    depends_on:
      - postgres
      - redis
    networks:
      - n8n-network
```

### Load Balancer
```yaml
# Add to docker-compose.yml
  nginx:
    # ... existing config
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./nginx/upstream.conf:/etc/nginx/conf.d/upstream.conf:ro
```

```nginx
# nginx/upstream.conf
upstream n8n_backend {
    server n8n:5678;
    server n8n-worker:5678;
}
```

## Security Best Practices

1. **Use strong passwords** for all services
2. **Enable basic authentication** for N8N
3. **Use HTTPS only** in production
4. **Regular security updates** for all images
5. **Network isolation** with custom networks
6. **Resource limits** to prevent abuse
7. **Regular backups** of data and configurations

## Troubleshooting

### Common Issues

1. **Port conflicts**: Check if ports are already in use
2. **Permission errors**: Ensure proper file permissions
3. **Database connection**: Verify database credentials
4. **SSL issues**: Check certificate paths and permissions
5. **Memory issues**: Monitor container resource usage

### Debug Commands
```bash
# Enter N8N container
docker-compose exec n8n sh

# Check N8N configuration
docker-compose exec n8n n8n config

# View environment variables
docker-compose exec n8n env

# Check file permissions
docker-compose exec n8n ls -la /home/node/.n8n
```

## Next Steps

1. Customize the configuration for your domain
2. Set up SSL certificates
3. Configure your firewall
4. Set up monitoring and alerting
5. Create backup automation
6. Test your workflows in production
7. Set up CI/CD for updates

For more advanced configurations, refer to the main deployment guide.
