#!/bin/bash
set -e

echo "🧬 Saudi Genome Platform Starting..."

# Show where static files are and if index.html exists
echo "Checking static files in /app/static:"
ls -la /app/static/ || echo "ERROR: /app/static does not exist"
if [ -f /app/static/index.html ]; then
    echo "✅ index.html found"
else
    echo "❌ index.html NOT FOUND – Flutter build may be missing"
fi

# Test nginx configuration
echo "Testing nginx configuration..."
nginx -t

# Prepare directories for nginx (fix permission issues)
mkdir -p /var/log/nginx /var/run/nginx
chown -R nginx:nginx /var/log/nginx /var/run/nginx

# Start nginx in foreground (daemon off) but in background using &
echo "Starting Nginx for Flutter Web..."
nginx -g "daemon off;" &
NGINX_PID=$!
echo "Nginx started with PID $NGINX_PID"

# Wait a moment for nginx to bind
sleep 2

# Check if nginx is still running
if kill -0 $NGINX_PID 2>/dev/null; then
    echo "✅ Nginx is running"
else
    echo "❌ Nginx crashed – check logs above"
    exit 1
fi

# Start FastAPI backend (foreground - main process)
echo "Starting FastAPI Backend on port 8000..."
cd /app/backend
export PYTHONPATH=/app
exec uvicorn api.main:app --host 0.0.0.0 --port 8000 --proxy-headers