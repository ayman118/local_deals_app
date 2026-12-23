@echo off
setlocal
cd /d "%~dp0"
call flutter pub get
if errorlevel 1 exit /b 1
pushd server
call npm.cmd ci --no-audit --no-fund
if errorlevel 1 exit /b 1
popd
echo Ready. Run .\start.cmd to launch both services.
