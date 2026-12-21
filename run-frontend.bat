@echo off
setlocal

set "FLUTTER=C:\flutter\bin\flutter.bat"
if not exist "%FLUTTER%" (
    where flutter >nul 2>&1
    if errorlevel 1 (
        echo Khong tim thay Flutter SDK. Kiem tra C:\flutter hoac PATH.
        exit /b 1
    )
    set "FLUTTER=flutter"
)

set "PORT_FILE=%~dp0backend\data\server.port"
if exist "%PORT_FILE%" (
    for /f "usebackq delims=" %%P in ("%PORT_FILE%") do call :probe %%P
)
if not defined BACKEND_PORT if defined PORT call :probe %PORT%
if not defined BACKEND_PORT (
    for /L %%P in (8080,1,8099) do (
        if not defined BACKEND_PORT call :probe %%P
    )
)
if not defined BACKEND_PORT (
    echo Khong tim thay backend QRClass dang chay tren cong 8080-8099.
    echo Hay chay run-backend.bat truoc. Neu dung cong khac, chay backend moi de tao server.port.
    exit /b 1
)
echo Tim thay backend tai cong %BACKEND_PORT%.

set "ADB=adb"
where adb >nul 2>&1
if errorlevel 1 (
    set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
)
if not "%ADB%"=="adb" if not exist "%ADB%" (
    echo Khong tim thay adb tai %ADB%.
    exit /b 1
)

set "DEVICE_ID=%~1"
if not defined DEVICE_ID (
    for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
        if "%%B"=="device" if not defined DEVICE_ID set "DEVICE_ID=%%A"
    )
)
if not defined DEVICE_ID (
    echo Khong co thiet bi Android san sang. Bat emulator hoac USB debugging.
    exit /b 1
)
echo Thiet bi: %DEVICE_ID%

if /I "%DEVICE_ID:~0,9%"=="emulator-" (
    set "BACKEND_URL=http://10.0.2.2:%BACKEND_PORT%"
) else (
    "%ADB%" -s "%DEVICE_ID%" reverse tcp:%BACKEND_PORT% tcp:%BACKEND_PORT%
    if errorlevel 1 (
        echo Khong tao duoc ket noi USB toi backend.
        exit /b 1
    )
    set "BACKEND_URL=http://127.0.0.1:%BACKEND_PORT%"
)
echo API: %BACKEND_URL%

cd /d "%~dp0"
call "%FLUTTER%" run -d "%DEVICE_ID%" --dart-define=API_BASE_URL=%BACKEND_URL%
exit /b %errorlevel%

:probe
curl.exe --silent --fail --max-time 2 "http://127.0.0.1:%~1/api/health" | findstr /C:"true" >nul
if not errorlevel 1 set "BACKEND_PORT=%~1"
exit /b 0
