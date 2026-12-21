@echo off
setlocal
set "PORT=%~1"
if not defined PORT set "PORT=8080"

where mvn >nul 2>&1
if errorlevel 1 (
    echo Khong tim thay Maven trong PATH.
    exit /b 1
)

curl.exe --silent --fail --max-time 2 "http://127.0.0.1:%PORT%/api/health" | findstr /C:"true" >nul
if not errorlevel 1 (
    echo Backend dang chay tai http://127.0.0.1:%PORT%
    exit /b 0
)

cd /d "%~dp0backend"
if errorlevel 1 exit /b 1
echo Dang khoi dong backend tai http://127.0.0.1:%PORT%
call mvn -q compile exec:java
exit /b %errorlevel%
