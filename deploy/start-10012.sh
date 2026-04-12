#!/bin/bash
set -e

LOG_FILE="/app/logs/startup-10012.log"
mkdir -p /app/logs /app/data

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [10012] $1" | tee -a "$LOG_FILE"
}

log "========================================"
log "Starting Todo Application - Instance 10012"
log "========================================"

log "Starting Nginx on port 10012..."
mkdir -p /run/nginx
nginx
if [ $? -eq 0 ]; then
    log "Nginx started successfully"
else
    log "ERROR: Failed to start Nginx"
    exit 1
fi

log "Starting SpringBoot Backend on port 10011..."
log "Data directory: $DATA_DIR"
log "Java options: $JAVA_OPTS"

cd /app
exec java $JAVA_OPTS \
    -Dserver.port=10011 \
    -Dlogging.file.path=/app/logs \
    -Dlogging.file.name=/app/logs/backend-10012.log \
    -jar backend.jar \
    >> "$LOG_FILE" 2>&1
