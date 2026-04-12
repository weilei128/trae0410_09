#!/bin/bash

HEALTH_LOG="/app/logs/healthcheck-10012.log"

log_health() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [10012-HEALTH] $1" >> "$HEALTH_LOG"
}

check_nginx() {
    if curl -sf http://127.0.0.1:10012/health/nginx > /dev/null 2>&1; then
        return 0
    else
        log_health "Nginx health check FAILED"
        return 1
    fi
}

check_backend() {
    if curl -sf http://127.0.0.1:10011/api/todos > /dev/null 2>&1; then
        return 0
    else
        log_health "Backend health check FAILED"
        return 1
    fi
}

NGINX_STATUS=$(check_nginx && echo "OK" || echo "FAIL")
BACKEND_STATUS=$(check_backend && echo "OK" || echo "FAIL")

if [ "$NGINX_STATUS" = "OK" ] && [ "$BACKEND_STATUS" = "OK" ]; then
    log_health "Health check PASSED - Nginx: $NGINX_STATUS, Backend: $BACKEND_STATUS"
    exit 0
else
    log_health "Health check FAILED - Nginx: $NGINX_STATUS, Backend: $BACKEND_STATUS"
    exit 1
fi
