#!/bin/bash
# ============================================
# 完整部署脚本 (10013 端口实例)
# ============================================

set -e

PORT=10013
IMAGE_NAME="todo-app-10013"
CONTAINER_NAME="todo-container-10013"
DATA_DIR="/opt/data10013"
LOGS_DIR="/opt/logs10013"
DEPLOY_DIR="/opt/deploy10013"

echo "========================================"
echo "开始部署 10013 端口实例"
echo "========================================"

# 1. 构建后端
echo "[1/5] 构建后端..."
cd $DEPLOY_DIR/backend
docker run --rm -v /opt/deploy10013/backend:/app -w /app maven:3.8-openjdk-8 mvn clean package -DskipTests
echo "后端构建完成"

# 2. 清理旧资源
echo "[2/5] 清理旧资源..."
docker stop $CONTAINER_NAME 2>/dev/null || true
docker rm $CONTAINER_NAME 2>/dev/null || true
docker rmi $IMAGE_NAME 2>/dev/null || true
fuser -k ${PORT}/tcp 2>/dev/null || true
echo "清理完成"

# 3. 创建目录
echo "[3/5] 创建数据目录..."
mkdir -p $DATA_DIR $LOGS_DIR

# 4. 构建镜像
echo "[4/5] 构建 Docker 镜像..."
cd $DEPLOY_DIR
docker build -f Dockerfile.deploy10013 -t $IMAGE_NAME .

# 5. 启动容器
echo "[5/5] 启动容器..."
docker run -d \
    --name $CONTAINER_NAME \
    --restart unless-stopped \
    -p ${PORT}:${PORT} \
    -v ${DATA_DIR}:/app10013/data \
    -v ${LOGS_DIR}:/app10013/logs \
    $IMAGE_NAME

echo "等待服务启动..."
sleep 15

# 验证
echo ""
echo "========================================"
echo "部署完成！"
echo "========================================"
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "服务测试:"
curl -s -o /dev/null -w "  前端: HTTP %{http_code}\n" http://localhost:${PORT}
curl -s -o /dev/null -w "  API:  HTTP %{http_code}\n" http://localhost:${PORT}/api/todos

echo ""
echo "访问: http://$(curl -s ifconfig.me):${PORT}"
