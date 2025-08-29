# N8N + React Project Deployment Guide

## Overview
This guide explains how to deploy your N8N workflow automation tool alongside your React application (`envoy-form-flow`) for a complete web application deployment.

## Project Structure
```
N8N/
├── n8n/                     # N8N configuration and workflows
│   ├── n8n.env             # N8N environment variables
│   ├── workflows/           # Your N8N workflows
│   └── [deployment guides]
├── envoy-form-flow/         # Your React application
│   ├── src/                 # React source code
│   ├── package.json         # React dependencies
│   └── [React files...]
└── README.md                # Project documentation
```

## 🚀 Quick Start Deployment

### 1. Docker Compose Setup (Recommended)

Create a `docker-compose.yml` file in your project root:

```yaml
# docker-compose.yml
version: '3.8'

services:
  # N8N Service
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
      
      # CORS Configuration (allow your React app)
      - N8N_CORS_ORIGIN=https://yourdomain.com,http://localhost:3000
      - N8N_CORS_CREDENTIALS=true
      - N8N_CORS_METHODS=GET,POST,PUT,DELETE,OPTIONS
      - N8N_CORS_ALLOWED_HEADERS=Content-Type,Authorization,X-Webhook-Token
      
      # Webhook Configuration
      - N8N_WEBHOOK_URL=https://yourdomain.com
      - WEBHOOK_TUNNEL_URL=https://yourdomain.com
      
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
      
    volumes:
      - n8n_data:/home/node/.n8n
      - ./n8n/workflows:/home/node/.n8n/workflows:ro
    depends_on:
      - postgres
      - redis
    networks:
      - app-network
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:5678/healthz"]
      interval: 30s
      timeout: 10s
      retries: 3

  # React Application
  react-app:
    build:
      context: ./envoy-form-flow
      dockerfile: Dockerfile
    restart: always
    ports:
      - "127.0.0.1:3000:3000"  # Only accessible locally
    environment:
      - REACT_APP_N8N_URL=https://yourdomain.com
      - REACT_APP_API_URL=https://yourdomain.com/api
    depends_on:
      - n8n
    networks:
      - app-network
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:3000"]
      interval: 30s
      timeout: 10s
      retries: 3

  # PostgreSQL Database
  postgres:
    image: postgres:15-alpine
    restart: always
    environment:
      - POSTGRES_DB=n8n
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=n8n_password
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./n8n/postgres-init:/docker-entrypoint-initdb.d
    networks:
      - app-network
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U n8n -d n8n"]
      interval: 10s
      timeout: 5s
      retries: 5

  # Redis Cache
  redis:
    image: redis:7-alpine
    restart: always
    command: redis-server --requirepass redis_password
    volumes:
      - redis_data:/data
    networks:
      - app-network
    healthcheck:
      test: ["CMD", "redis-cli", "--raw", "incr", "ping"]
      interval: 10s
      timeout: 3s
      retries: 5

  # Nginx Reverse Proxy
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
      - react-app
    networks:
      - app-network

volumes:
  n8n_data:
    driver: local
  postgres_data:
    driver: local
  redis_data:
    driver: local

networks:
  app-network:
    driver: bridge
```

### 2. Create React Dockerfile

Create `envoy-form-flow/Dockerfile`:

```dockerfile
# envoy-form-flow/Dockerfile
FROM node:18-alpine

# Set working directory
WORKDIR /app

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm ci --only=production

# Copy source code
COPY . .

# Build the React app
RUN npm run build

# Install serve to run the built app
RUN npm install -g serve

# Expose port
EXPOSE 3000

# Start the application
CMD ["serve", "-s", "build", "-l", "3000"]
```

### 3. Create Nginx Configuration

Create `nginx/nginx.conf`:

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

Create `nginx/sites-available/app`:

```nginx
# nginx/sites-available/app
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
    
    # React App (Frontend)
    location / {
        proxy_pass http://react-app:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Timeouts
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
    
    # N8N API and Web Interface
    location /n8n/ {
        proxy_pass http://n8n:5678/;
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
    
    # Health check endpoints
    location /healthz {
        proxy_pass http://n8n:5678/healthz;
        access_log off;
    }
    
    location /healthz-react {
        proxy_pass http://react-app:3000;
        access_log off;
    }
}
```

### 4. Environment Configuration

Create `.env` file in your project root:

```bash
# .env
N8N_ENCRYPTION_KEY=your-super-secret-encryption-key-32-chars
N8N_BASIC_AUTH_PASSWORD=your-secure-password
POSTGRES_PASSWORD=n8n_password
REDIS_PASSWORD=redis_password
DOMAIN=yourdomain.com
REACT_APP_N8N_URL=https://yourdomain.com/n8n
REACT_APP_API_URL=https://yourdomain.com/api
```

### 5. React App Configuration

Update `envoy-form-flow/src/config/webhook.ts`:

```typescript
// envoy-form-flow/src/config/webhook.ts
export const N8N_CONFIG = {
  // N8N Webhook URL
  WEBHOOK_URL: process.env.REACT_APP_N8N_URL || 'http://localhost:5678',
  
  // API Base URL
  API_BASE_URL: process.env.REACT_APP_API_URL || 'http://localhost:3000/api',
  
  // Webhook endpoints
  ENDPOINTS: {
    CONTACT_FORM: '/webhook/contact-form',
    WORKFLOW_STATUS: '/webhook/status',
  },
  
  // Authentication
  AUTH: {
    HEADER: 'X-Webhook-Token',
    TOKEN: process.env.REACT_APP_WEBHOOK_TOKEN || 'your-webhook-token',
  }
};

export const sendToN8N = async (endpoint: string, data: any) => {
  try {
    const response = await fetch(`${N8N_CONFIG.WEBHOOK_URL}${endpoint}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        [N8N_CONFIG.AUTH.HEADER]: N8N_CONFIG.AUTH.TOKEN,
      },
      body: JSON.stringify(data),
    });
    
    if (!response.ok) {
      throw new Error(`HTTP error! status: ${response.status}`);
    }
    
    return await response.json();
  } catch (error) {
    console.error('Error sending to N8N:', error);
    throw error;
  }
};
```

### 6. Update Contact Form Component

Update `envoy-form-flow/src/components/ContactForm.tsx`:

```typescript
// envoy-form-flow/src/components/ContactForm.tsx
import { sendToN8N, N8N_CONFIG } from '../config/webhook';

// ... existing imports and component code ...

const handleSubmit = async (data: FormData) => {
  try {
    // Send form data to N8N webhook
    const response = await sendToN8N(N8N_CONFIG.ENDPOINTS.CONTACT_FORM, {
      name: data.name,
      email: data.email,
      message: data.message,
      timestamp: new Date().toISOString(),
      source: 'react-app'
    });
    
    // Handle success
    console.log('Form submitted successfully:', response);
    
    // You can add success notification here
    
  } catch (error) {
    console.error('Error submitting form:', error);
    // Handle error - show error message to user
  }
};

// ... rest of component code ...
```

## 🚀 Deployment Commands

### Start All Services:
```bash
# Create necessary directories
mkdir -p nginx/sites-available nginx/sites-enabled ssl postgres-init

# Start all services
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f
```

### Stop Services:
```bash
# Stop all services
docker-compose down

# Stop and remove volumes (WARNING: This will delete all data)
docker-compose down -v
```

### Update Services:
```bash
# Pull latest images
docker-compose pull

# Rebuild and restart
docker-compose up -d --build
```

## 🔧 Development Setup

### Local Development:
```bash
# Start N8N locally
cd n8n
n8n start

# Start React app
cd ../envoy-form-flow
npm start
```

### Environment Variables for Development:
Create `envoy-form-flow/.env.local`:

```bash
# envoy-form-flow/.env.local
REACT_APP_N8N_URL=http://localhost:5678
REACT_APP_API_URL=http://localhost:3000/api
REACT_APP_WEBHOOK_TOKEN=dev-token
```

## 📱 Access Your Application

- **React App**: https://yourdomain.com
- **N8N Interface**: https://yourdomain.com/n8n
- **Health Checks**: 
  - React: https://yourdomain.com/healthz-react
  - N8N: https://yourdomain.com/healthz

## 🔒 Security Considerations

1. **Use strong passwords** for all services
2. **Enable HTTPS** with SSL certificates
3. **Configure CORS** properly for your domain
4. **Set up authentication** for N8N
5. **Use environment variables** for sensitive data
6. **Regular security updates** for all images

## 📊 Monitoring and Maintenance

### Health Checks:
```bash
# Check all services
docker-compose ps

# Check specific service logs
docker-compose logs -f react-app
docker-compose logs -f n8n
```

### Backup Strategy:
```bash
# Backup database
docker-compose exec postgres pg_dump -U n8n n8n > backup_$(date +%Y%m%d_%H%M%S).sql

# Backup React app build
docker cp react-app:/app/build ./backup/react-build-$(date +%Y%m%d_%H%M%S)
```

## 🎯 Next Steps

1. **Customize the configuration** for your domain
2. **Set up SSL certificates** using Let's Encrypt
3. **Configure your domain DNS** to point to your server
4. **Test the integration** between React and N8N
5. **Set up monitoring** and alerting
6. **Create backup automation**

## 🆘 Troubleshooting

### Common Issues:

1. **CORS errors**: Check CORS configuration in N8N
2. **Webhook not working**: Verify webhook URL and authentication
3. **Database connection**: Check PostgreSQL credentials and connectivity
4. **React app not loading**: Check Nginx configuration and proxy settings

### Debug Commands:
```bash
# Check service status
docker-compose ps

# View service logs
docker-compose logs -f [service-name]

# Enter service container
docker-compose exec [service-name] sh

# Check network connectivity
docker-compose exec nginx ping n8n
docker-compose exec nginx ping react-app
```

Your N8N + React application is now ready for production deployment! 🎉
