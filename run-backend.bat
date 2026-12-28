@echo off
rem Mo may chu QRClass. Cach dung: run-backend.bat [cong], mac dinh la 8080
setlocal
set "PORT=%~1"
if not defined PORT set "PORT=8080"

rem --- Can Maven de bien dich va chay code Java ---
where mvn >nul 2>&1
if errorlevel 1 (
    echo Khong tim thay Maven trong PATH.
    exit /b 1
)

rem --- May chu da chay roi thi khong mo them ---
curl.exe --silent --fail --max-time 2 "http://127.0.0.1:%PORT%/api/health" | findstr /C:"true" >nul
if not errorlevel 1 (
    echo Backend dang chay tai http://127.0.0.1:%PORT%
    exit /b 0
)

rem --- Bien dich va chay lop vn.qrclass.Server ---
cd /d "%~dp0backend"
if errorlevel 1 exit /b 1
echo Dang khoi dong backend tai http://127.0.0.1:%PORT%
call mvn -q compile exec:java
exit /b %errorlevel%
