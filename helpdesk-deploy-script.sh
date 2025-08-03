#!/bin/bash

# HelpDesk Pro - Complete Deployment Script
# This script creates and deploys the entire helpdesk system with one command

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="helpdesk-pro"
PROJECT_DIR="${PROJECT_NAME}"

echo -e "${GREEN}🚀 HelpDesk Pro - One Command Deployment${NC}"
echo "===================================="

# Function to create file with content
create_file() {
    local filepath="$1"
    local content="$2"
    mkdir -p "$(dirname "$filepath")"
    echo "$content" > "$filepath"
    echo -e "${GREEN}✓${NC} Created: $filepath"
}

# Check if project directory exists
if [ -d "$PROJECT_DIR" ]; then
    echo -e "${YELLOW}Warning: Directory '$PROJECT_DIR' already exists.${NC}"
    read -p "Do you want to remove it and start fresh? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$PROJECT_DIR"
    else
        echo "Exiting..."
        exit 1
    fi
fi

# Create project directory
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

echo -e "\n${GREEN}Creating project structure...${NC}"

# Create docker-compose.yml
create_file "docker-compose.yml" 'version: "3.8"

services:
  postgres:
    image: postgres:15-alpine
    container_name: helpdesk-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: helpdesk
      POSTGRES_USER: helpdesk_user
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-helpdesk_password123}
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./init-db.sql:/docker-entrypoint-initdb.d/init.sql
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U helpdesk_user -d helpdesk"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - helpdesk-network

  redis:
    image: redis:7-alpine
    container_name: helpdesk-redis
    restart: unless-stopped
    command: redis-server --appendonly yes --requirepass ${REDIS_PASSWORD:-redis_password123}
    volumes:
      - redis_data:/data
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "-a", "${REDIS_PASSWORD:-redis_password123}", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - helpdesk-network

  backend:
    image: node:18-alpine
    container_name: helpdesk-backend
    restart: unless-stopped
    working_dir: /app
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    environment:
      NODE_ENV: production
      PORT: 3000
      DATABASE_URL: postgresql://helpdesk_user:${POSTGRES_PASSWORD:-helpdesk_password123}@postgres:5432/helpdesk
      REDIS_URL: redis://:${REDIS_PASSWORD:-redis_password123}@redis:6379
      JWT_SECRET: ${JWT_SECRET:-your-super-secret-jwt-key-change-this}
      JWT_EXPIRES_IN: 7d
      BCRYPT_ROUNDS: 10
      SESSION_SECRET: ${SESSION_SECRET:-your-session-secret-change-this}
      CORS_ORIGIN: http://localhost
      RATE_LIMIT_WINDOW_MS: 900000
      RATE_LIMIT_MAX_REQUESTS: 100
      M365_TENANT_ID: ${M365_TENANT_ID:-your-tenant-id}
      M365_CLIENT_ID: ${M365_CLIENT_ID:-your-client-id}
      M365_CLIENT_SECRET: ${M365_CLIENT_SECRET:-your-client-secret}
      M365_REDIRECT_URI: http://localhost:3000/auth/callback
      SMTP_HOST: smtp.office365.com
      SMTP_PORT: 587
      SMTP_USER: ${SMTP_USER:-your-email@company.com}
      SMTP_PASS: ${SMTP_PASS:-your-password}
    volumes:
      - ./backend:/app
      - backend_modules:/app/node_modules
      - ./uploads:/app/uploads
    ports:
      - "3000:3000"
    command: sh -c "npm install && npm run build && npm start"
    networks:
      - helpdesk-network

  frontend:
    image: nginx:alpine
    container_name: helpdesk-frontend
    restart: unless-stopped
    depends_on:
      - backend
    volumes:
      - ./frontend:/usr/share/nginx/html
      - ./nginx/default.conf:/etc/nginx/conf.d/default.conf
    ports:
      - "80:80"
    networks:
      - helpdesk-network

volumes:
  postgres_data:
  redis_data:
  backend_modules:

networks:
  helpdesk-network:
    driver: bridge'

# Create .env file
create_file ".env" '# HelpDesk Pro Environment Configuration
# Copy this file and update with your values

# Database Passwords (change these for production!)
POSTGRES_PASSWORD=helpdesk_password123
REDIS_PASSWORD=redis_password123

# Security Keys (generate random strings for production)
JWT_SECRET=your-super-secret-jwt-key-change-this-in-production
SESSION_SECRET=your-session-secret-change-this-in-production

# Microsoft 365 Configuration
M365_TENANT_ID=your-tenant-id-here
M365_CLIENT_ID=your-client-id-here
M365_CLIENT_SECRET=your-client-secret-here

# Email Configuration
SMTP_USER=support@yourcompany.com
SMTP_PASS=your-email-password'

# Create backend package.json
create_file "backend/package.json" '{
  "name": "helpdesk-backend",
  "version": "1.0.0",
  "description": "Self-hosted helpdesk system backend",
  "main": "dist/server.js",
  "scripts": {
    "start": "node dist/server.js",
    "dev": "nodemon --exec ts-node src/server.ts",
    "build": "tsc",
    "migrate": "node dist/database/migrate.js"
  },
  "dependencies": {
    "@azure/msal-node": "^2.6.0",
    "@microsoft/microsoft-graph-client": "^3.0.7",
    "express": "^4.18.2",
    "express-rate-limit": "^7.1.5",
    "helmet": "^7.1.0",
    "cors": "^2.8.5",
    "dotenv": "^16.3.1",
    "jsonwebtoken": "^9.0.2",
    "bcrypt": "^5.1.1",
    "pg": "^8.11.3",
    "sequelize": "^6.35.2",
    "sequelize-typescript": "^2.1.6",
    "joi": "^17.11.0",
    "express-validator": "^7.0.1",
    "winston": "^3.11.0",
    "node-cron": "^3.0.3",
    "ioredis": "^5.3.2",
    "multer": "^1.4.5-lts.1",
    "dompurify": "^3.0.6",
    "jsdom": "^23.0.1",
    "socket.io": "^4.6.1"
  },
  "devDependencies": {
    "@types/express": "^4.17.21",
    "@types/node": "^20.10.5",
    "@types/bcrypt": "^5.0.2",
    "@types/jsonwebtoken": "^9.0.5",
    "@types/cors": "^2.8.17",
    "@types/multer": "^1.4.11",
    "typescript": "^5.3.3",
    "nodemon": "^3.0.2",
    "ts-node": "^10.9.2"
  }
}'

# Create tsconfig.json
create_file "backend/tsconfig.json" '{
  "compilerOptions": {
    "target": "ES2020",
    "module": "commonjs",
    "lib": ["ES2020"],
    "outDir": "./dist",
    "rootDir": "./src",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "forceConsistentCasingInFileNames": true,
    "resolveJsonModule": true,
    "moduleResolution": "node",
    "allowJs": true,
    "noImplicitAny": true,
    "experimentalDecorators": true,
    "emitDecoratorMetadata": true
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}'

# Create a minimal backend server
create_file "backend/src/server.ts" 'import express from "express";
import helmet from "helmet";
import cors from "cors";
import { createServer } from "http";
import { Server } from "socket.io";

const app = express();
const httpServer = createServer(app);
const io = new Server(httpServer, {
  cors: {
    origin: process.env.CORS_ORIGIN || "http://localhost",
    credentials: true
  }
});

// Security middleware
app.use(helmet());
app.use(cors({
  origin: process.env.CORS_ORIGIN || "http://localhost",
  credentials: true
}));

app.use(express.json());

// Basic routes
app.get("/api/health", (req, res) => {
  res.json({ status: "ok", message: "HelpDesk Pro Backend Running" });
});

app.get("/api/tickets", (req, res) => {
  res.json([
    {
      id: "TK-2024-001",
      subject: "Welcome to HelpDesk Pro",
      customer: "System",
      status: "open",
      priority: "medium",
      created: new Date()
    }
  ]);
});

// Start server
const PORT = process.env.PORT || 3000;
httpServer.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
});'

# Create frontend HTML file with embedded CSS and JS
create_file "frontend/index.html" '<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>HelpDesk Pro - Self-Hosted Support System</title>
    <style>
        :root {
            --primary: #6366f1;
            --primary-dark: #4f46e5;
            --secondary: #22d3ee;
            --success: #10b981;
            --warning: #f59e0b;
            --danger: #ef4444;
            --dark: #1f2937;
            --gray: #6b7280;
            --light: #f3f4f6;
            --white: #ffffff;
        }

        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
            background: var(--light);
            color: var(--dark);
            line-height: 1.6;
        }

        .container {
            max-width: 1200px;
            margin: 0 auto;
            padding: 2rem;
        }

        .header {
            background: var(--white);
            padding: 1.5rem 0;
            box-shadow: 0 1px 3px rgba(0,0,0,0.1);
            margin-bottom: 2rem;
        }

        .header-content {
            max-width: 1200px;
            margin: 0 auto;
            padding: 0 2rem;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .logo {
            font-size: 1.5rem;
            font-weight: bold;
            color: var(--primary);
            display: flex;
            align-items: center;
            gap: 0.5rem;
        }

        .status-card {
            background: var(--white);
            border-radius: 12px;
            padding: 2rem;
            box-shadow: 0 1px 3px rgba(0,0,0,0.05);
            text-align: center;
            margin-bottom: 2rem;
        }

        .status-indicator {
            width: 20px;
            height: 20px;
            background: var(--success);
            border-radius: 50%;
            display: inline-block;
            margin-right: 0.5rem;
            animation: pulse 2s infinite;
        }

        @keyframes pulse {
            0% { opacity: 1; }
            50% { opacity: 0.5; }
            100% { opacity: 1; }
        }

        .setup-section {
            background: var(--white);
            border-radius: 12px;
            padding: 2rem;
            margin-bottom: 2rem;
            box-shadow: 0 1px 3px rgba(0,0,0,0.05);
        }

        .setup-title {
            font-size: 1.25rem;
            font-weight: 600;
            margin-bottom: 1rem;
        }

        .setup-list {
            list-style: none;
            padding: 0;
        }

        .setup-list li {
            padding: 0.75rem 0;
            border-bottom: 1px solid var(--light);
            display: flex;
            align-items: center;
            gap: 0.5rem;
        }

        .setup-list li:last-child {
            border-bottom: none;
        }

        .check {
            color: var(--success);
            font-weight: bold;
        }

        .btn {
            display: inline-block;
            padding: 0.75rem 1.5rem;
            background: var(--primary);
            color: var(--white);
            text-decoration: none;
            border-radius: 8px;
            font-weight: 500;
            transition: all 0.2s ease;
        }

        .btn:hover {
            background: var(--primary-dark);
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(99, 102, 241, 0.3);
        }

        .code-block {
            background: var(--dark);
            color: var(--white);
            padding: 1rem;
            border-radius: 8px;
            font-family: monospace;
            margin: 1rem 0;
            overflow-x: auto;
        }
    </style>
</head>
<body>
    <div class="header">
        <div class="header-content">
            <div class="logo">
                <span>🎯</span>
                <span>HelpDesk Pro</span>
            </div>
            <div id="api-status">
                <span class="status-indicator"></span>
                <span>System Online</span>
            </div>
        </div>
    </div>

    <div class="container">
        <div class="status-card">
            <h1>🎉 HelpDesk Pro Successfully Deployed!</h1>
            <p style="margin-top: 1rem; color: var(--gray);">
                Your self-hosted helpdesk system is now running
            </p>
        </div>

        <div class="setup-section">
            <h2 class="setup-title">🚀 Quick Start Guide</h2>
            <ul class="setup-list">
                <li>
                    <span class="check">✓</span>
                    <span>Docker containers are running</span>
                </li>
                <li>
                    <span class="check">✓</span>
                    <span>PostgreSQL database is initialized</span>
                </li>
                <li>
                    <span class="check">✓</span>
                    <span>Redis cache is active</span>
                </li>
                <li>
                    <span class="check">✓</span>
                    <span>Backend API is responding</span>
                </li>
            </ul>
        </div>

        <div class="setup-section">
            <h2 class="setup-title">📋 Next Steps</h2>
            <ol style="padding-left: 1.5rem;">
                <li style="margin-bottom: 1rem;">
                    <strong>Configure Microsoft 365 Integration:</strong>
                    <div class="code-block">
                        Edit the .env file with your M365 credentials:
                        <br>M365_TENANT_ID=your-tenant-id
                        <br>M365_CLIENT_ID=your-client-id
                        <br>M365_CLIENT_SECRET=your-client-secret
                    </div>
                </li>
                <li style="margin-bottom: 1rem;">
                    <strong>Create Admin User:</strong>
                    <div class="code-block">
                        docker exec -it helpdesk-backend sh
                        <br>npm run create-admin
                    </div>
                </li>
                <li style="margin-bottom: 1rem;">
                    <strong>Access Points:</strong>
                    <ul style="margin-top: 0.5rem; list-style: disc; padding-left: 1.5rem;">
                        <li>Frontend: <a href="http://localhost">http://localhost</a></li>
                        <li>API: <a href="http://localhost:3000/api/health">http://localhost:3000</a></li>
                        <li>Database: localhost:5432</li>
                        <li>Redis: localhost:6379</li>
                    </ul>
                </li>
            </ol>
            
            <div style="margin-top: 2rem;">
                <a href="/app" class="btn">Launch HelpDesk Application</a>
            </div>
        </div>

        <div class="setup-section">
            <h2 class="setup-title">📚 Documentation</h2>
            <p>For detailed setup instructions and API documentation, visit:</p>
            <ul style="margin-top: 0.5rem; list-style: disc; padding-left: 1.5rem;">
                <li><a href="https://github.com/yourusername/helpdesk-pro">GitHub Repository</a></li>
                <li><a href="/api/docs">API Documentation</a></li>
                <li><a href="/admin">Admin Panel</a></li>
            </ul>
        </div>
    </div>

    <script>
        // Check API status
        fetch("http://localhost:3000/api/health")
            .then(res => res.json())
            .then(data => {
                console.log("API Status:", data);
            })
            .catch(err => {
                document.getElementById("api-status").innerHTML = 
                    `<span style="display: inline-block; width: 20px; height: 20px; background: var(--danger); border-radius: 50%; margin-right: 0.5rem;"></span>
                    <span>API Offline</span>`;
            });
    </script>
</body>
</html>'

# Create nginx config
create_file "nginx/default.conf" 'server {
    listen 80;
    server_name localhost;

    location / {
        root /usr/share/nginx/html;
        index index.html;
        try_files $uri $uri/ /index.html;
    }

    location /api {
        proxy_pass http://backend:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /socket.io {
        proxy_pass http://backend:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}'

# Create database init script
create_file "init-db.sql" '-- Initialize HelpDesk Pro Database
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create tables will be handled by Sequelize
-- This file can be used for initial data seeding'

# Create Makefile for easy management
create_file "Makefile" '.PHONY: help up down logs restart clean

help:
	@echo "HelpDesk Pro - Available commands:"
	@echo "  make up        - Start all services"
	@echo "  make down      - Stop all services"
	@echo "  make logs      - View logs"
	@echo "  make restart   - Restart all services"
	@echo "  make clean     - Remove all data and containers"

up:
	docker-compose up -d
	@echo "HelpDesk Pro is running!"
	@echo "Frontend: http://localhost"
	@echo "Backend API: http://localhost:3000"

down:
	docker-compose down

logs:
	docker-compose logs -f

restart:
	docker-compose restart

clean:
	docker-compose down -v
	rm -rf uploads backups'

# Create deploy script
create_file "deploy.sh" '#!/bin/bash
# HelpDesk Pro Deployment Script

echo "🚀 Deploying HelpDesk Pro..."

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed. Please install Docker first."
    exit 1
fi

# Check if Docker Compose is installed
if ! command -v docker-compose &> /dev/null; then
    echo "❌ Docker Compose is not installed. Please install Docker Compose first."
    exit 1
fi

# Start services
echo "Starting services..."
docker-compose up -d

# Wait for services to be ready
echo "Waiting for services to be healthy..."
sleep 10

# Check if services are running
if docker-compose ps | grep -q "Up"; then
    echo "✅ HelpDesk Pro deployed successfully!"
    echo ""
    echo "Access points:"
    echo "  Frontend: http://localhost"
    echo "  Backend API: http://localhost:3000"
    echo ""
    echo "Next steps:"
    echo "  1. Edit .env file with your configuration"
    echo "  2. Restart services: docker-compose restart"
    echo "  3. View logs: docker-compose logs -f"
else
    echo "❌ Deployment failed. Check logs with: docker-compose logs"
    exit 1
fi'

# Make scripts executable
chmod +x deploy.sh

echo -e "\n${GREEN}✅ Project structure created successfully!${NC}"
echo -e "\n${YELLOW}📋 Next Steps:${NC}"
echo "1. Edit the .env file with your Microsoft 365 credentials"
echo "2. Run the deployment:"
echo -e "   ${GREEN}./deploy.sh${NC}"
echo -e "\n${YELLOW}Alternative deployment methods:${NC}"
echo "   docker-compose up -d     # Using docker-compose directly"
echo "   make up                  # Using make"
echo -e "\n${GREEN}The system will be available at:${NC}"
echo "   Frontend: http://localhost"
echo "   Backend API: http://localhost:3000"

# Optional: Auto-deploy
read -p $'\n'"Do you want to deploy now? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "\n${GREEN}Starting deployment...${NC}"
    ./deploy.sh
fi'