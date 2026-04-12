#!/bin/sh

echo "=== Health Check for 10011 Instance ==="

BACKEND_STATUS=0
NGINX_STATUS=0
SUPERVISOR_STATUS=0

if curl -sf http://127.0.0.1:8080/api/todos > /dev/null 2>&1; then
    echo "[OK] Backend API is responding (port 8080)"
    BACKEND_STATUS=1
else
    echo "[FAIL] Backend API not responding (port 8080)"
fi

if curl -sf http://127.0.0.1:10011/ > /dev/null 2>&1; then
    echo "[OK] Nginx frontend is responding (port 10011)"
    NGINX_STATUS=1
else
    echo "[FAIL] Nginx frontend not responding (port 10011)"
fi

if supervisorctl status > /dev/null 2>&1; then
    echo "[OK] Supervisor is running"
    SUPERVISOR_STATUS=1
else
    echo "[FAIL] Supervisor not running"
fi

if [ $BACKEND_STATUS -eq 1 ] && [ $NGINX_STATUS -eq 1 ] && [ $SUPERVISOR_STATUS -eq 1 ]; then
    echo "[SUCCESS] All services healthy"
    exit 0
else
    echo "[FAILED] One or more services unhealthy"
    exit 1
fi
