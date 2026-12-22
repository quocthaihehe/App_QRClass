@echo off
rem Keo file Excel danh sach lop tha vao file nay. Them --dong-y phia sau thi nhap luon, khong hoi.
rem File mau: nhap-lop\mau-nhap-lop.xlsx
setlocal
chcp 65001 >nul
set "TEP=%~f1"
if "%~1"=="" (
    echo Hay keo file Excel tha vao nhap-lop.bat.
    echo File mau nam trong thu muc nhap-lop, dang mo thu muc do...
    start "" "%~dp0nhap-lop"
    pause
    exit /b 1
)
cd /d "%~dp0server"

where node >nul 2>&1
if errorlevel 1 (
    echo Khong tim thay Node.js. Cai ban 22.13 tro len tai https://nodejs.org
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

call npm run -s setup
call npm run -s build
if errorlevel 1 (
    pause
    exit /b 1
)
node --disable-warning=ExperimentalWarning --env-file=.env dist\import\cli.js "%TEP%" %2
set "KQ=%errorlevel%"
echo.
if not "%~2"=="--dong-y" pause
exit /b %KQ%
