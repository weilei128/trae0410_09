# Docker 单容器部署方案 - 端口 10011 实例

## ============================================
## 1. 完整 Dockerfile (Dockerfile-10011)
## ============================================

```dockerfile
FROM maven:3.8-openjdk-8 AS backend-build
WORKDIR /app/backend
COPY backend/pom.xml .
RUN mvn dependency:go-offline -B
COPY backend/src ./src
RUN mvn clean package -DskipTests

FROM node:18-alpine AS frontend-build
WORKDIR /app/frontend
COPY frontend/package*.json ./
RUN npm install --registry=https://registry.npmmirror.com
COPY frontend .
RUN npm run build

FROM openjdk:8-jdk-alpine
LABEL app=todo-10011
LABEL port=10011

RUN apk add --no-cache nginx supervisor curl tzdata && \
    cp /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone

WORKDIR /app

RUN mkdir -p /app/data /app/logs/nginx /app/logs/backend /var/log/supervisor

COPY --from=backend-build /app/backend/target/*.jar /app/backend-10011.jar
COPY --from=frontend-build /app/frontend/dist /usr/share/nginx/html-10011

COPY nginx-10011.conf /etc/nginx/conf.d/default.conf
COPY supervisord-10011.conf /etc/supervisord.conf
COPY healthcheck-10011.sh /app/healthcheck.sh
RUN chmod +x /app/healthcheck.sh

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD /bin/sh /app/healthcheck.sh

EXPOSE 10011

ENV DATA_DIR=/app/data
ENV SERVER_PORT=10011

CMD ["/usr/bin/supervisord", "-c", "/etc/supervisord.conf"]
```

## ============================================
## 2. 本地打包 + 上传命令
## ============================================

### 2.1 本地打包后端 Jar
```bash
cd backend
mvn clean package -DskipTests
cd ..
```

### 2.2 本地打包前端 dist
```bash
cd frontend
npm install --registry=https://registry.npmmirror.com
npm run build
cd ..
```

### 2.3 上传所有部署文件到服务器
```bash
scp -r backend/target/*.jar root@49.235.161.106:/opt/deploy-10011/
scp -r frontend/dist root@49.235.161.106:/opt/deploy-10011/
scp Dockerfile-10011 root@49.235.161.106:/opt/deploy-10011/Dockerfile
scp nginx-10011.conf root@49.235.161.106:/opt/deploy-10011/
scp supervisord-10011.conf root@49.235.161.106:/opt/deploy-10011/
scp healthcheck-10011.sh root@49.235.161.106:/opt/deploy-10011/
```

## ============================================
## 3. 服务器端：镜像构建 + 容器创建启动
## ============================================

### 3.1 SSH 登录服务器
```bash
ssh root@49.235.161.106
```

### 3.2 创建部署目录
```bash
mkdir -p /opt/deploy-10011
mkdir -p /opt/data-10011
mkdir -p /opt/logs-10011/nginx
mkdir -p /opt/logs-10011/backend
cd /opt/deploy-10011
```

### 3.3 清理 10011 旧容器、旧进程、旧镜像
```bash
docker stop todo-container-10011 2>/dev/null || true
docker rm todo-container-10011 2>/dev/null || true
docker rmi todo-image-10011 2>/dev/null || true
docker ps -a | grep 10011 | awk '{print $1}' | xargs -r docker rm -f
docker images | grep 10011 | awk '{print $3}' | xargs -r docker rmi -f
```

### 3.4 构建镜像
```bash
docker build -t todo-image-10011 .
```

### 3.5 创建并启动容器（端口映射 + 数据挂载 + 日志持久化）
```bash
docker run -d \
  --name todo-container-10011 \
  --restart=always \
  -p 10011:10011 \
  -v /opt/data-10011:/app/data \
  -v /opt/logs-10011:/app/logs \
  --memory=1g \
  --cpus=1 \
  todo-image-10011
```

## ============================================
## 4. 容器运维命令
## ============================================

### 4.1 停止容器
```bash
docker stop todo-container-10011
```

### 4.2 删除容器
```bash
docker rm -f todo-container-10011
```

### 4.3 查看容器运行状态
```bash
docker ps -a | grep 10011
```

### 4.4 查看实时日志
```bash
docker logs -f --tail=100 todo-container-10011
```

### 4.5 查看后端日志（宿主机挂载）
```bash
tail -f /opt/logs-10011/backend/backend-10011.log
```

### 4.6 查看 Nginx 访问日志（宿主机挂载）
```bash
tail -f /opt/logs-10011/nginx/access-10011.log
```

### 4.7 查看 Nginx 错误日志
```bash
tail -f /opt/logs-10011/nginx/error-10011.log
```

### 4.8 健康检查 - 查看容器健康状态
```bash
docker inspect --format='{{.State.Health.Status}}' todo-container-10011
```

### 4.9 手动执行健康检查
```bash
docker exec todo-container-10011 sh /app/healthcheck.sh
```

### 4.10 进入容器内部
```bash
docker exec -it todo-container-10011 /bin/sh
```

### 4.11 查看容器内进程状态
```bash
docker exec todo-container-10011 supervisorctl status
```

### 4.12 重启容器内后端服务
```bash
docker exec todo-container-10011 supervisorctl restart backend
```

### 4.13 重启容器内 Nginx
```bash
docker exec todo-container-10011 supervisorctl restart nginx
```

## ============================================
## 5. 重新部署更新步骤
## ============================================

```bash
# 1. 本地重新打包
cd backend && mvn clean package -DskipTests && cd ..
cd frontend && npm run build && cd ..

# 2. 上传新包
scp backend/target/*.jar root@49.235.161.106:/opt/deploy-10011/
scp -r frontend/dist root@49.235.161.106:/opt/deploy-10011/

# 3. 服务器执行更新
ssh root@49.235.161.106 "
  cd /opt/deploy-10011 && \
  docker stop todo-container-10011 && \
  docker rm todo-container-10011 && \
  docker rmi todo-image-10011 && \
  docker build -t todo-image-10011 . && \
  docker run -d \
    --name todo-container-10011 \
    --restart=always \
    -p 10011:10011 \
    -v /opt/data-10011:/app/data \
    -v /opt/logs-10011:/app/logs \
    todo-image-10011 && \
  sleep 10 && \
  docker ps | grep 10011
"

# 4. 验证服务
echo "等待服务启动..."
sleep 30
curl -i http://49.235.161.106:10011/api/todos
```

## ============================================
## 6. 健康检查及日志留存配置
## ============================================

### 6.1 Docker 内置健康检查配置
- 检查间隔：30秒
- 超时时间：10秒
- 启动延迟：60秒（等待SpringBoot启动完成）
- 重试次数：3次失败后标记为 unhealthy

### 6.2 端口架构说明（关键修复）
| 服务 | 端口 | 说明 |
|------|------|------|
| Nginx对外端口 | 10011 | 用户浏览器访问端口 |
| SpringBoot后端 | 8080 | 容器内部使用，不对外暴露 |
| Nginx代理 | - | `/api` 请求自动转发到 `127.0.0.1:8080` |

> **修复说明**：之前的端口冲突导致前端访问失败，现在前后端端口分离

### 6.3 健康检查脚本内容 (healthcheck-10011.sh)
- 检测后端 API: `http://127.0.0.1:8080/api/todos` (容器内部)
- 检测 Nginx 前端: `http://127.0.0.1:10011/` (对外端口)
- 检测 Supervisor 进程管理

### 6.3 日志留存方案（全部挂载到宿主机）

| 日志类型 | 容器内路径 | 宿主机路径 | 说明 |
|---------|-----------|-----------|------|
| 后端应用日志 | /app/logs/backend/backend-10011.log | /opt/logs-10011/backend/backend-10011.log | SpringBoot 运行日志 |
| 后端标准输出 | /app/logs/backend/stdout-10011.log | /opt/logs-10011/backend/stdout-10011.log | 控制台输出日志 |
| 后端错误输出 | /app/logs/backend/stderr-10011.log | /opt/logs-10011/backend/stderr-10011.log | 错误输出日志 |
| Nginx 访问日志 | /app/logs/nginx/access-10011.log | /opt/logs-10011/nginx/access-10011.log | HTTP 请求日志 |
| Nginx 错误日志 | /app/logs/nginx/error-10011.log | /opt/logs-10011/nginx/error-10011.log | Nginx 错误日志 |
| Supervisor 日志 | /app/logs/supervisord-10011.log | /opt/logs-10011/supervisord-10011.log | 进程管理日志 |

### 6.4 数据持久化
- 后端数据目录：容器内 `/app/data` → 宿主机 `/opt/data-10011`
- 数据文件永久保存，重建容器不丢失数据

### 6.5 服务可用性验证
```bash
# 验证前端访问
curl -I http://49.235.161.106:10011/

# 验证后端 API
curl http://49.235.161.106:10011/api/todos

# 浏览器访问
echo "请在浏览器访问: http://49.235.161.106:10011"
```
