#!/bin/bash
# ============================================
# 10011 端口实例一键部署脚本（服务器端执行）
# ============================================

set -e

echo "============================================"
echo "  Todo Application 10011 实例一键部署"
echo "============================================"

DEPLOY_DIR="/opt/deploy-10011"
DATA_DIR="/opt/data-10011"
LOGS_DIR="/opt/logs-10011"
IMAGE_NAME="todo-image-10011"
CONTAINER_NAME="todo-container-10011"
PORT=10011

echo "[1/8] 创建目录结构..."
mkdir -p $DEPLOY_DIR
mkdir -p $DATA_DIR
mkdir -p $LOGS_DIR/nginx
mkdir -p $LOGS_DIR/backend
echo "  ✓ 目录创建完成"

echo "[2/8] 清理旧容器和旧镜像..."
docker stop $CONTAINER_NAME 2>/dev/null || true
docker rm $CONTAINER_NAME 2>/dev/null || true
docker rmi $IMAGE_NAME 2>/dev/null || true
docker ps -a | grep $PORT | awk '{print $1}' | xargs -r docker rm -f 2>/dev/null || true
docker images | grep $PORT | awk '{print $3}' | xargs -r docker rmi -f 2>/dev/null || true
echo "  ✓ 旧资源清理完成"

cd $DEPLOY_DIR

echo "[3/8] 检查部署文件..."
files=("Dockerfile" "nginx-10011.conf" "supervisord-10011.conf" "healthcheck-10011.sh")
for file in "${files[@]}"; do
    if [ ! -f "$file" ]; then
        echo "  ✗ 缺失文件: $file"
        exit 1
    fi
done
echo "  ✓ 所有部署文件就绪"

echo "[4/8] 检查Jar包和dist..."
if [ ! -f "*.jar" 2>/dev/null ]; then
    echo "  ⚠ 未找到Jar包，将使用Dockerfile多阶段构建"
fi
if [ ! -d "dist" ]; then
    echo "  ⚠ 未找到dist目录，将使用Dockerfile多阶段构建"
fi
echo "  ✓ 构建源检查完成"

echo "[5/8] 构建Docker镜像..."
docker build -t $IMAGE_NAME .
echo "  ✓ 镜像构建完成"

echo "[6/8] 启动容器..."
docker run -d \
  --name $CONTAINER_NAME \
  --restart=always \
  -p $PORT:$PORT \
  -v $DATA_DIR:/app/data \
  -v $LOGS_DIR:/app/logs \
  --memory=1g \
  --cpus=1 \
  $IMAGE_NAME
echo "  ✓ 容器启动完成"

echo "[7/8] 等待服务启动 (60秒)..."
sleep 60

echo "[8/8] 健康检查验证..."
echo ""
echo "  容器状态:"
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""
echo "  健康状态:"
docker inspect --format='{{.State.Health.Status}}' $CONTAINER_NAME
echo ""
echo "  容器内进程:"
docker exec $CONTAINER_NAME supervisorctl status
echo ""
echo "  测试后端API(容器内):"
docker exec $CONTAINER_NAME curl -s http://127.0.0.1:8080/api/todos || echo "API测试失败"
echo ""
echo "  测试前端页面+API代理(通过Nginx):"
curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:$PORT/ && echo " (200=成功)"
echo ""
echo "  测试Nginx API转发:"
curl -s http://127.0.0.1:$PORT/api/todos || echo "Nginx API转发测试失败"
echo ""

echo "============================================"
echo "  部署完成！"
echo "============================================"
echo "  访问地址: http://49.235.161.106:$PORT"
echo "  后端API:  http://49.235.161.106:$PORT/api/todos"
echo ""
echo "  查看日志: docker logs -f $CONTAINER_NAME"
echo "  数据目录: $DATA_DIR"
echo "  日志目录: $LOGS_DIR"
echo "============================================"
