#!/bin/bash
# ============================================
# 服务器端完整部署脚本 (10013 端口实例)
# 包含：Node安装、前端构建、后端打包、Docker部署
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
echo "开始完整部署 10013 端口实例"
echo "========================================"

# 步骤1: 安装 Node.js (如果未安装)
echo "[1/8] 检查并安装 Node.js..."
if ! command -v node &> /dev/null; then
    echo "  Node.js 未安装，正在安装..."
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt-get install -y nodejs
    echo "  Node.js 安装完成: $(node --version)"
else
    echo "  Node.js 已安装: $(node --version)"
fi

# 步骤2: 安装 Maven (如果未安装)
echo "[2/8] 检查 Maven..."
if ! command -v mvn &> /dev/null; then
    echo "  正在安装 Maven..."
    apt-get update && apt-get install -y maven
fi
echo "  Maven: $(mvn --version | head -1)"

# 步骤3: 前端构建
echo "[3/8] 构建前端项目..."
cd $DEPLOY_DIR/frontend
# 安装依赖
npm install
echo "  依赖安装完成"
# 构建（修改配置使API指向相对路径）
cat > vue.config.js << 'VUEEOF'
const { defineConfig } = require('@vue/cli-service')
module.exports = defineConfig({
  transpileDependencies: true,
  publicPath: '/',
  devServer: {
    proxy: {
      '/api': {
        target: 'http://localhost:10011',
        changeOrigin: true
      }
    }
  }
})
VUEEOF
npm run build
echo "  前端构建完成"

# 步骤4: 后端构建
echo "[4/8] 构建后端项目..."
cd $DEPLOY_DIR/backend
mvn clean package -DskipTests
echo "  后端构建完成"

# 步骤5: 清理旧资源
echo "[5/8] 清理旧资源..."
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

# 清理 10013 端口相关进程
echo "  检查端口占用..."
fuser -k ${PORT}/tcp 2>/dev/null || true

echo "清理完成"

# 步骤6: 创建数据目录
echo "[6/8] 创建数据目录..."
mkdir -p $DATA_DIR
mkdir -p $LOGS_DIR
chmod 755 $DATA_DIR
chmod 755 $LOGS_DIR
echo "  数据目录: $DATA_DIR"
echo "  日志目录: $LOGS_DIR"

# 步骤7: 构建 Docker 镜像
echo "[7/8] 构建 Docker 镜像..."
cd $DEPLOY_DIR
docker build -f Dockerfile.deploy10013 -t $IMAGE_NAME .
echo "镜像构建完成: $IMAGE_NAME"

# 步骤8: 启动容器
echo "[8/8] 启动容器..."
docker run -d \
    --name $CONTAINER_NAME \
    --restart unless-stopped \
    -p ${PORT}:${PORT} \
    -v ${DATA_DIR}:/app10013/data \
    -v ${LOGS_DIR}:/app10013/logs \
    $IMAGE_NAME

echo "容器启动命令已执行"

# 等待服务启动
echo ""
echo "等待服务启动..."
sleep 10

# 检查容器状态
for i in {1..30}; do
    CONTAINER_STATUS=$(docker inspect -f '{{.State.Status}}' $CONTAINER_NAME 2>/dev/null || echo "unknown")
    if [ "$CONTAINER_STATUS" = "running" ]; then
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${PORT} 2>/dev/null || echo "000")
        if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "304" ]; then
            echo "服务启动成功！"
            break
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

# 验证部署
echo ""
echo "========================================"
echo "部署完成！"
echo "========================================"
echo "容器状态:"
docker ps --filter "name=$CONTAINER_NAME" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "服务测试:"
echo "  - 前端页面:"
curl -s -o /dev/null -w "    HTTP 状态: %{http_code}\n" http://localhost:${PORT}

echo "  - 后端 API:"
curl -s -o /dev/null -w "    HTTP 状态: %{http_code}\n" http://localhost:${PORT}/api/todos

echo ""
echo "访问地址: http://$(curl -s ifconfig.me 2>/dev/null || echo '服务器IP'):${PORT}"
echo "========================================"
