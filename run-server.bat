@echo off
setlocal
cd /d "%~dp0server"

where node >nul 2>&1
if errorlevel 1 (
    echo Khong tim thay Node.js. Cai ban 22.13 tro len tai https://nodejs.org
    pause
    exit /b 1
)
node -e "const [a,b]=process.versions.node.split('.').map(Number);process.exit(a>22||(a===22&&b>=13)?0:1)"
if errorlevel 1 (
    echo Node.js tren may qua cu, can ban 22.13 tro len. Ban hien tai:
    node -v
    pause
    exit /b 1
)

node scripts\check-deps.js
if errorlevel 1 (
    echo Dang tai thu vien con thieu...
    call npm install --no-audit --no-fund
    if errorlevel 1 (
        echo Tai thu vien that bai, kiem tra mang roi chay lai.
        pause
        exit /b 1
    )
)

echo Dang mo server. Nhan Ctrl+C de tat.
call npm run start:local
if errorlevel 1 pause
