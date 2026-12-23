@echo off
setlocal
cd /d "%~dp0"
if not exist "server\node_modules\express" (
 pushd server
 call npm.cmd ci --no-audit --no-fund
 if errorlevel 1 exit /b 1
 popd
)
if not exist "build\web\main.dart.js" (
 call flutter build web --no-web-resources-cdn
 if errorlevel 1 exit /b 1
)
node server\phone.js
if errorlevel 1 pause
