#!/bin/bash
# ============================================
# 10013 端口实例启动脚本
# ============================================

set -e

LOG_FILE="/app10013/logs/app10013.log"
HEALTH_LOG="/app10013/logs/health10013.log"

# 日志函数
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 清理函数
cleanup() {
    log "正在关闭服务..."
    kill $BACKEND_PID 2>/dev/null || true
    nginx -s stop 2>/dev/null || true
    exit 0
}
trap cleanup SIGTERM SIGINT

log "========================================"
log "启动 10013 端口实例服务"
log "========================================"

# 启动后端服务（端口 10011，内部使用）
log "启动 SpringBoot 后端服务..."
cd /app10013/backend
java -jar -Dserver.port=10011 -Ddata.dir=/app10013/data app.jar >> "$LOG_FILE" 2>&1 &
BACKEND_PID=$!
log "后端服务 PID: $BACKEND_PID"

# 等待后端启动
sleep 5
for i in {1..30}; do
    if curl -s http://localhost:10011/api/todos > /dev/null 2>&1; then
        log "后端服务启动成功"
        break
    fi
    if [ $i -eq 30 ]; then
        log "后端服务启动超时"
        exit 1
    fi
    sleep 1
done

# 启动 Nginx（端口 10013）
log "启动 Nginx 服务（端口 10013）..."
nginx
curl -s http://localhost:10013 > /dev/null 2>&1
if [ $? -eq 0 ]; then
    log "Nginx 启动成功"
else
    log "Nginx 启动可能有问题，继续监控..."
fi

log "========================================"
log "所有服务启动完成"
log "访问地址: http://服务器IP:10013"
log "========================================"

# 健康检查循环
while true; do
    sleep 30

    # 检查后端健康
    BACKEND_HEALTH=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:10011/api/todos 2>/dev/null || echo "000")

    # 检查 Nginx 健康
    NGINX_HEALTH=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:10013 2>/dev/null || echo "000")

    # 记录健康状态
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Backend: $BACKEND_HEALTH, Nginx: $NGINX_HEALTH" >> "$HEALTH_LOG"

    # 如果服务异常，尝试重启
    if [ "$BACKEND_HEALTH" != "200" ]; then
        log "后端服务异常 (HTTP $BACKEND_HEALTH)，尝试重启..."
        kill $BACKEND_PID 2>/dev/null || true
        cd /app10013/backend
        java -jar -Dserver.port=10011 -Ddata.dir=/app10013/data app.jar >> "$LOG_FILE" 2>&1 &
        BACKEND_PID=$!
        log "后端服务已重启，新 PID: $BACKEND_PID"
    fi

    if [ "$NGINX_HEALTH" != "200" ] && [ "$NGINX_HEALTH" != "304" ]; then
        log "Nginx 服务异常 (HTTP $NGINX_HEALTH)，尝试重启..."
        nginx -s reload 2>/dev/null || nginx
        log "Nginx 已重启"
    fi
done
