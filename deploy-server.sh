#!/bin/bash
# ============================================
# 服务器端部署脚本 (10013 端口实例)
# ============================================

set -e

# 配置
PORT=10013
IMAGE_NAME="todo-app-10013"
CONTAINER_NAME="todo-container-10013"
DATA_DIR="/opt/data10013"
LOGS_DIR="/opt/logs10013"
DEPLOY_DIR="/opt/deploy10013"

echo "========================================"
echo "开始部署 10013 端口实例"
echo "========================================"

# 步骤1: 清理旧资源
echo "[1/6] 清理旧资源..."
# 停止并删除旧容器
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "  停止旧容器: $CONTAINER_NAME"
    docker stop $CONTAINER_NAME 2>/dev/null || true
    echo "  删除旧容器: $CONTAINER_NAME"
    docker rm $CONTAINER_NAME 2>/dev/null || true
fi

# 删除旧镜像
if docker images --format '{{.Repository}}' | grep -q "^${IMAGE_NAME}$"; then
    echo "  删除旧镜像: $IMAGE_NAME"
    docker rmi $IMAGE_NAME 2>/dev/null || true
fi

# 清理 10013 端口相关进程（防止端口占用）
echo "  检查端口占用..."
fuser -k ${PORT}/tcp 2>/dev/null || true

echo "清理完成"

# 步骤2: 创建数据目录
echo "[2/6] 创建数据目录..."
mkdir -p $DATA_DIR
mkdir -p $LOGS_DIR
chmod 755 $DATA_DIR
chmod 755 $LOGS_DIR
echo "  数据目录: $DATA_DIR"
echo "  日志目录: $LOGS_DIR"

# 步骤3: 构建 Docker 镜像
echo "[3/6] 构建 Docker 镜像..."
cd $DEPLOY_DIR
docker build -f Dockerfile.deploy10013 -t $IMAGE_NAME .
echo "镜像构建完成: $IMAGE_NAME"

# 步骤4: 启动容器
echo "[4/6] 启动容器..."
docker run -d \
    --name $CONTAINER_NAME \
    --restart unless-stopped \
    -p ${PORT}:${PORT} \
    -v ${DATA_DIR}:/app10013/data \
    -v ${LOGS_DIR}:/app10013/logs \
    $IMAGE_NAME

echo "容器启动命令已执行"

# 步骤5: 等待服务启动
echo "[5/6] 等待服务启动..."
sleep 10

# 检查容器状态
for i in {1..30}; do
    CONTAINER_STATUS=$(docker inspect -f '{{.State.Status}}' $CONTAINER_NAME 2>/dev/null || echo "unknown")
    if [ "$CONTAINER_STATUS" = "running" ]; then
        # 检查健康检查状态
        HEALTH_STATUS=$(docker inspect -f '{{.State.Health.Status}}' $CONTAINER_NAME 2>/dev/null || echo "unknown")
        if [ "$HEALTH_STATUS" = "healthy" ] || [ "$HEALTH_STATUS" = "unknown" ]; then
            # 尝试访问服务
            HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${PORT} 2>/dev/null || echo "000")
            if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "304" ]; then
                echo "服务启动成功！"
                break
            fi
        fi
    fi
    
    if [ $i -eq 30 ]; then
        echo "服务启动超时，请检查日志"
        echo "查看日志: docker logs $CONTAINER_NAME"
        exit 1
    fi
    
    echo "  等待中... ($i/30)"
    sleep 2
done

# 步骤6: 验证部署
echo "[6/6] 验证部署..."
echo "  容器状态:"
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "  服务测试:"
echo "  - 前端页面:"
curl -s -o /dev/null -w "    HTTP 状态: %{http_code}\n" http://localhost:${PORT}

echo "  - 后端 API:"
curl -s -o /dev/null -w "    HTTP 状态: %{http_code}\n" http://localhost:${PORT}/api/todos

echo ""
echo "========================================"
echo "部署完成！"
echo "========================================"
echo "访问地址: http://$(curl -s ifconfig.me 2>/dev/null || echo '服务器IP'):${PORT}"
echo ""
echo "运维命令:"
echo "  查看日志:   docker logs -f $CONTAINER_NAME"
echo "  停止服务:   docker stop $CONTAINER_NAME"
echo "  重启服务:   docker restart $CONTAINER_NAME"
echo "  进入容器:   docker exec -it $CONTAINER_NAME bash"
echo "========================================"
