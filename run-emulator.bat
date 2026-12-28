@echo off
rem ============================================================
rem  Chay toan bo QRClass tren may ao Android bang mot lenh:
rem    1. Mo may chu (backend) neu chua chay
rem    2. Mo may ao Android neu chua mo
rem    3. Cai app len may ao va noi app voi API cua may chu
rem
rem  Cach dung:
rem    run-emulator.bat              dung may ao dau tien tim thay
rem    run-emulator.bat Pixel_9      chon may ao theo ten
rem ============================================================
setlocal

rem --- Tim bo cong cu Android SDK ---
set "SDK=%LOCALAPPDATA%\Android\Sdk"
if not exist "%SDK%\emulator\emulator.exe" if defined ANDROID_HOME set "SDK=%ANDROID_HOME%"
if not exist "%SDK%\emulator\emulator.exe" if defined ANDROID_SDK_ROOT set "SDK=%ANDROID_SDK_ROOT%"
set "EMULATOR=%SDK%\emulator\emulator.exe"
set "ADB=%SDK%\platform-tools\adb.exe"
if not exist "%EMULATOR%" (
    echo Khong tim thay may ao Android. Mo Android Studio, vao SDK Manager va cai "Android Emulator".
    exit /b 1
)
if not exist "%ADB%" (
    echo Khong tim thay adb tai "%ADB%".
    exit /b 1
)
rem Them hai cong cu vao PATH de goi ngan gon la "adb" va "emulator"
set "PATH=%SDK%\platform-tools;%SDK%\emulator;%PATH%"

rem --- Buoc 1: mo may chu trong mot cua so rieng ---
call :check_server
if defined SERVER_OK (
    echo [1/3] May chu dang chay san.
) else (
    echo [1/3] Dang mo may chu...
    start "QRClass - May chu" cmd /k call "%~dp0run-backend.bat"
)

rem --- Buoc 2: mo may ao ---
call :find_emulator
if defined DEVICE (
    echo [2/3] May ao %DEVICE% dang mo san.
    goto wait_boot
)
set "AVD=%~1"
if not defined AVD (
    for /f "delims=" %%A in ('emulator -list-avds ^| findstr /V /B INFO') do (
        if not defined AVD set "AVD=%%A"
    )
)
if not defined AVD (
    echo Chua co may ao nao. Mo Android Studio, vao Device Manager va tao mot may ao.
    exit /b 1
)
echo [2/3] Dang mo may ao %AVD%...
start "" "%EMULATOR%" -avd "%AVD%"

:wait_boot
rem --- Cho Android khoi dong xong, toi da khoang 5 phut ---
set /a TRIES=0
:wait_boot_loop
call :find_emulator
set "BOOTED="
if defined DEVICE (
    for /f %%B in ('adb -s %DEVICE% shell getprop sys.boot_completed 2^>nul') do set "BOOTED=%%B"
)
if "%BOOTED%"=="1" goto wait_server
set /a TRIES+=1
if %TRIES% geq 100 (
    echo May ao khoi dong qua lau. Hay kiem tra cua so may ao roi chay lai.
    exit /b 1
)
call :sleep 3
goto wait_boot_loop

:wait_server
rem --- Cho may chu san sang, toi da khoang 2 phut (lan dau Maven phai tai thu vien) ---
set /a TRIES=0
:wait_server_loop
call :check_server
if defined SERVER_OK goto run_app
set /a TRIES+=1
if %TRIES% geq 60 (
    echo May chu chua chay duoc. Xem loi trong cua so "QRClass - May chu".
    exit /b 1
)
call :sleep 2
goto wait_server_loop

:run_app
rem --- Buoc 3: run-frontend.bat tu tim cong may chu va truyen dia chi API vao app ---
echo [3/3] Dang cai app len %DEVICE%...
call "%~dp0run-frontend.bat" %DEVICE%
exit /b %errorlevel%


rem ================= Cac ham nho =================

rem Dat SERVER_OK=1 neu may chu tra loi o cong 8080
:check_server
set "SERVER_OK="
curl.exe --silent --fail --max-time 2 "http://127.0.0.1:8080/api/health" | findstr /C:"true" >nul
if not errorlevel 1 set "SERVER_OK=1"
exit /b 0

rem Dat DEVICE bang ten may ao dang mo, vi du emulator-5554
:find_emulator
set "DEVICE="
for /f "tokens=1,2" %%A in ('adb devices ^| findstr /B emulator-') do (
    if "%%B"=="device" if not defined DEVICE set "DEVICE=%%A"
)
exit /b 0

rem Cho mot so giay
:sleep
ping -n %~1 127.0.0.1 >nul
exit /b 0
