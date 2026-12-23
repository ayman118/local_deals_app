@echo off
setlocal
cd /d "%~dp0"
if not exist "server\node_modules\express" (
 call setup.cmd
 if errorlevel 1 exit /b 1
)
start "DealDrop API - close after your demo" /D "%~dp0server" cmd.exe /k "npm.cmd start"
echo Once Flutter is ready open http://127.0.0.1:8080 in Firefox.
call flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8080
