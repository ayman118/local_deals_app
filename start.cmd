@echo off
setlocal
cd /d "%~dp0"
if not exist "server\node_modules\express" (
 call setup.cmd
 if errorlevel 1 exit /b 1
)
if /i not "%~1"=="--rebuild" if exist "build\web\.live-products-v1" if exist "build\web\index.html" if exist "build\web\main.dart.js" goto launch
call flutter build web --no-web-resources-cdn
if errorlevel 1 exit /b 1
type nul > "build\web\.live-products-v1"
:launch
cd server
if exist .env (
  node --env-file=.env server.js --firefox
) else (
  node server.js --firefox
)
