@echo off
rem Chay QRClass tren may ao bang mot lenh: mo server, mo may ao, cai app
rem Chon may ao theo ten: run-emulator.bat Pixel_9
rem App tu tim dia chi server nen khong can nhap IP, dien thoai that thi dung run-phone.bat
rem Phat trien tu file cua Phuc (nhanh dev5)
setlocal

set "SDK=%LOCALAPPDATA%\Android\Sdk"
if not exist "%SDK%\emulator\emulator.exe" if defined ANDROID_HOME set "SDK=%ANDROID_HOME%"
if not exist "%SDK%\emulator\emulator.exe" (
    echo Khong tim thay may ao Android. Mo Android Studio, vao SDK Manager va cai "Android Emulator".
    pause
    exit /b 1
)
set "PATH=%SDK%\platform-tools;%SDK%\emulator;%PATH%"

rem Kiem tra Flutter truoc, thieu thi bao ngay chu khong doi toi buoc cai app
call :find_flutter
if not defined FLUTTER_OK (
    echo Khong tim thay Flutter. Them thu muc flutter\bin vao PATH cua Windows roi chay lai.
    pause
    exit /b 1
)

rem --- Buoc 1: server ---
rem Server dang chay thi dung luon, chua chay thi mo o cua so rieng
call :check_server
if defined SERVER_OK (
    echo [1/3] Server dang chay san.
) else (
    echo [1/3] Dang mo server...
    start "QRClass - Server" cmd /k call "%~dp0run-server.bat"
)

rem --- Buoc 2: may ao ---
rem May ao dang mo thi dung luon, chua mo thi mo may ghi sau ten file hoac may dau tien
call :find_emulator
if defined DEVICE goto wait_boot
set "AVD=%~1"
if not defined AVD (
    for /f "delims=" %%A in ('emulator -list-avds ^| findstr /V /B INFO') do (
        if not defined AVD set "AVD=%%A"
    )
)
if not defined AVD (
    echo Chua co may ao nao. Mo Android Studio, vao Device Manager va tao mot may ao.
    pause
    exit /b 1
)
echo [2/3] Dang mo may ao %AVD%...
start "" "%SDK%\emulator\emulator.exe" -avd "%AVD%"

rem Cho may ao khoi dong xong, moi 2 giay hoi mot lan
:wait_boot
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
    echo May ao khoi dong qua lau. Kiem tra cua so may ao roi chay lai.
    pause
    exit /b 1
)
call :sleep 3
goto wait_boot_loop

rem Cho server san sang roi moi cai app
:wait_server
set /a TRIES=0
:wait_server_loop
call :check_server
if defined SERVER_OK goto run_app
set /a TRIES+=1
if %TRIES% geq 60 (
    echo Server chua chay duoc. Xem loi trong cua so "QRClass - Server".
    pause
    exit /b 1
)
call :sleep 2
goto wait_server_loop

rem --- Buoc 3: app ---
:run_app
echo [3/3] Dang cai app len %DEVICE%...
cd /d "%~dp0"
call flutter run -d %DEVICE%
exit /b %errorlevel%

rem Tim Flutter: co san trong PATH thi dung, khong thi doc noi cai dat trong android\local.properties
rem File do do Android Studio hoac Flutter tu tao, co dong flutter.sdk=C:\\flutter
:find_flutter
set "FLUTTER_OK="
where flutter >nul 2>&1
if not errorlevel 1 (
    set "FLUTTER_OK=1"
    exit /b 0
)
set "FLUTTER_SDK="
if exist "%~dp0android\local.properties" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%~dp0android\local.properties") do (
        if "%%A"=="flutter.sdk" set "FLUTTER_SDK=%%B"
    )
)
if not defined FLUTTER_SDK set "FLUTTER_SDK=C:\flutter"
rem Trong file moi dau \ duoc viet hai lan nen doi lai thanh mot
set "FLUTTER_SDK=%FLUTTER_SDK:\\=\%"
if not exist "%FLUTTER_SDK%\bin\flutter.bat" exit /b 0
set "PATH=%FLUTTER_SDK%\bin;%PATH%"
set "FLUTTER_OK=1"
exit /b 0

rem Hoi thu server tren laptop, co tra loi thi dat SERVER_OK
:check_server
set "SERVER_OK="
curl.exe --silent --fail --max-time 2 "http://127.0.0.1:3000/health" | findstr /C:"status" >nul
if not errorlevel 1 set "SERVER_OK=1"
exit /b 0

rem Lay may ao dau tien dang chay, ten may ao bat dau bang emulator-
:find_emulator
set "DEVICE="
for /f "tokens=1,2" %%A in ('adb devices ^| findstr /B emulator-') do (
    if "%%B"=="device" if not defined DEVICE set "DEVICE=%%A"
)
exit /b 0

rem Cho vai giay bang lenh ping
:sleep
ping -n %~1 127.0.0.1 >nul
exit /b 0
