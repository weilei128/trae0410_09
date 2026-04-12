@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

REM ============================================
REM 本地打包 + 上传脚本 (10013 端口实例)
REM ============================================

set SERVER_IP=49.235.161.106
set SERVER_USER=root
set REMOTE_DIR=/opt/deploy10013
set LOCAL_DIST=frontend\dist

echo ============================================
echo 开始 10013 端口实例部署流程
echo ============================================

REM 步骤1: 前端打包
echo [1/5] 正在打包前端项目...
cd frontend
call npm run build
if errorlevel 1 (
    echo 前端打包失败！
    exit /b 1
)
cd ..
echo 前端打包完成

REM 步骤2: 后端打包
echo [2/5] 正在打包后端项目...
cd backend
call mvn clean package -DskipTests
if errorlevel 1 (
    echo 后端打包失败！
    exit /b 1
)
cd ..
echo 后端打包完成

REM 步骤3: 检查必要文件
echo [3/5] 检查必要文件...
if not exist "backend\target\todo-app-1.0.0.jar" (
    echo 错误: 找不到后端 Jar 包
    exit /b 1
)
if not exist "frontend\dist\index.html" (
    echo 错误: 找不到前端 dist 包
    exit /b 1
)
echo 文件检查通过

REM 步骤4: 创建部署包
echo [4/5] 创建部署包...
if exist deploy10013-temp rmdir /s /q deploy10013-temp
mkdir deploy10013-temp
mkdir deploy10013-temp\backend\target
mkdir deploy10013-temp\frontend\dist
xcopy /s /e /y backend\target\*.jar deploy10013-temp\backend\target\
xcopy /s /e /y frontend\dist\* deploy10013-temp\frontend\dist\
copy Dockerfile.deploy10013 deploy10013-temp\
copy nginx-10013.conf deploy10013-temp\
echo 部署包创建完成

REM 步骤5: 上传到服务器
echo [5/5] 上传到服务器 %SERVER_IP%...
ssh %SERVER_USER%@%SERVER_IP% "mkdir -p %REMOTE_DIR%"
if errorlevel 1 (
    echo SSH 连接失败，请检查密钥配置
    exit /b 1
)

scp -r deploy10013-temp\* %SERVER_USER%@%SERVER_IP%:%REMOTE_DIR%/
if errorlevel 1 (
    echo 文件上传失败
    exit /b 1
)

REM 清理临时文件
rmdir /s /q deploy10013-temp

echo ============================================
echo 上传完成！
echo 请在服务器上执行以下命令完成部署：
echo   cd %REMOTE_DIR% ^&^& bash deploy-server.sh
echo ============================================
