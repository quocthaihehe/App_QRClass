@echo off
rem Chay QRClass tren dien thoai that bang mot lenh: mo server, cho dien thoai, cai app
rem Dien thoai can bat "Go loi USB" va cam cap vao laptop
rem Co nhieu dien thoai thi ghi ma may: run-phone.bat R58M12ABCDE (xem ma bang lenh adb devices)
rem App tu tim dia chi server nen khong can nhap IP
setlocal

rem Tim cong cu adb trong bo Android SDK, adb dung de noi chuyen voi dien thoai
set "SDK=%LOCALAPPDATA%\Android\Sdk"
if not exist "%SDK%\platform-tools\adb.exe" if defined ANDROID_HOME set "SDK=%ANDROID_HOME%"
if not exist "%SDK%\platform-tools\adb.exe" (
    echo Khong tim thay adb. Mo Android Studio, vao SDK Manager va cai "Android SDK Platform-Tools".
    pause
    exit /b 1
)
set "PATH=%SDK%\platform-tools;%PATH%"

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

rem --- Buoc 2: dien thoai ---
rem Moi 2 giay kiem tra mot lan, toi da 60 lan la khoang 2 phut
echo [2/3] Dang tim dien thoai...
set /a TRIES=0
set "HINT="
:wait_phone_loop
call :find_phone %1
if defined DEVICE goto wait_server
rem Dien thoai da cam nhung chua cho phep thi nhac mot lan
if defined LOCKED if not defined HINT (
    echo Mo khoa dien thoai va bam "Cho phep" o hop thoai Go loi USB.
    set "HINT=1"
)
set /a TRIES+=1
if %TRIES% geq 60 (
    echo Khong thay dien thoai. Kiem tra cap USB va muc "Go loi USB" trong Tuy chon nha phat trien.
    pause
    exit /b 1
)
call :sleep 3
goto wait_phone_loop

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
call :sleep 3
goto wait_server_loop

rem --- Buoc 3: app ---
:run_app
rem Noi cong 3000 cua dien thoai sang cong 3000 cua laptop qua cap USB
rem Nho vay app vao duoc server ke ca khi khac WiFi hoac bi tuong lua chan
adb -s "%DEVICE%" reverse tcp:3000 tcp:3000 >nul
if errorlevel 1 echo Khong noi duoc qua cap, app se tu tim server qua WiFi.
echo [3/3] Dang cai app len %DEVICE%...
echo Rut cap ra van dung duoc neu dien thoai va laptop chung WiFi.
cd /d "%~dp0"
call flutter run -d "%DEVICE%"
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

rem Lay dien thoai dau tien trong danh sach adb, bo qua may ao (ten bat dau bang emulator-)
rem Co ghi ma may thi chi lay dung may do
:find_phone
set "DEVICE="
set "LOCKED="
for /f "tokens=1,2" %%A in ('adb devices 2^>nul ^| findstr /V /B emulator-') do (
    if "%%B"=="unauthorized" set "LOCKED=1"
    if "%%B"=="device" if not defined DEVICE (
        if "%~1"=="" set "DEVICE=%%A"
        if "%~1"=="%%A" set "DEVICE=%%A"
    )
)
exit /b 0

rem Cho vai giay, dung ping vi lenh timeout loi khi chay tu cua so khac
rem Lan ping dau khong phai cho nen so 3 la cho 2 giay
:sleep
ping -n %~1 127.0.0.1 >nul
exit /b 0
