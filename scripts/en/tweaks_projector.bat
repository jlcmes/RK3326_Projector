@echo off
setlocal EnableDelayedExpansion
rem Tweaks for the RK3326 (TXCZ) projector. Everything is reversible with option 9.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "LOG=tweaks_log.txt"
set "OUT=projector_settings.txt"
set "OLDHOME=com.shzhtxcz.txbox.launcher/com.shzhtxcz.txbox.SplashActivity"

set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"

%ADB% connect %DEV%
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo CANNOT CONNECT. Check the projector is on Wi-Fi with Internet Adb enabled.
  pause
  exit /b 1
)

:menu
echo.
echo ===== PROJECTOR TWEAKS %DEV% =====
echo  1 - Install Projectivy (put the .apk or .apkm in the "apps" folder)
echo  2 - Set Projectivy as home screen
echo  3 - Faster menus (animations at 0.5x)
echo  4 - TRY 180-degree rotation (ceiling mount)
echo  5 - Dump system settings to a file (read only)
echo  9 - UNDO everything (stock home, normal animations and rotation)
echo  0 - Exit
set "OP="
set /p "OP=Choose option: "
if "%OP%"=="1" goto instalar
if "%OP%"=="2" goto inicio
if "%OP%"=="3" goto anim
if "%OP%"=="4" goto giro
if "%OP%"=="5" goto volcar
if "%OP%"=="9" goto deshacer
if "%OP%"=="0" exit /b 0
goto menu

:instalar
if not exist "apps" mkdir "apps"
set "F="
for %%A in (apps\*.apkm apps\*.apk) do if not defined F set "F=%%A"
if not defined F (
  echo No .apk or .apkm found in the "apps" folder. Download it and try again.
  goto menu
)
echo Installing !F! ...
>> "%LOG%" echo [%date% %time%] install !F!
if /i "!F:~-5!"==".apkm" (
  if exist "apps\_tmp" rmdir /s /q "apps\_tmp"
  copy /y "!F!" "apps\_tmp.zip" >nul
  powershell -NoProfile -Command "Expand-Archive -Force 'apps\_tmp.zip' 'apps\_tmp'"
  del "apps\_tmp.zip"
  set "LISTA="
  for %%S in (apps\_tmp\*.apk) do set "LISTA=!LISTA! "%%S""
  if not defined LISTA (
    echo The .apkm could not be opened. Download the plain .apk version if available.
    goto menu
  )
  %ADB% -s %DEV% install-multiple -r !LISTA!
  rmdir /s /q "apps\_tmp"
) else (
  %ADB% -s %DEV% install -r "!F!"
)
goto menu

:buscarpkg
set "PPKG="
for /f "tokens=2 delims=:" %%L in ('%ADB% -s %DEV% shell pm list packages spocky') do set "PPKG=%%L"
exit /b 0

:inicio
call :buscarpkg
if not defined PPKG (
  echo Projectivy is not installed. Use option 1 first.
  goto menu
)
set "COMP="
for /f "tokens=*" %%L in ('%ADB% -s %DEV% shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME !PPKG!') do set "COMP=%%L"
echo Component found: !COMP!
echo !COMP! | find "/" >nul
if errorlevel 1 (
  echo Projectivy home activity not found. Open it once on the projector and retry.
  goto menu
)
>> "%LOG%" echo [%date% %time%] home !COMP!
%ADB% -s %DEV% shell cmd package set-home-activity !COMP!
echo Press the Home button on the remote to check it.
goto menu

:anim
>> "%LOG%" echo [%date% %time%] animations 0.5
%ADB% -s %DEV% shell settings put global window_animation_scale 0.5
%ADB% -s %DEV% shell settings put global transition_animation_scale 0.5
%ADB% -s %DEV% shell settings put global animator_duration_scale 0.5
echo Done.
goto menu

:giro
>> "%LOG%" echo [%date% %time%] rotate 180
%ADB% -s %DEV% shell settings put system accelerometer_rotation 0
%ADB% -s %DEV% shell settings put system user_rotation 2
echo Check the menu and the HDMI picture. If it did not rotate or looks wrong, use option 9.
goto menu

:volcar
echo Dumping settings...
> "%OUT%" echo PROJECTOR SETTINGS %DEV%
>> "%OUT%" echo === settings system
%ADB% -s %DEV% shell settings list system >> "%OUT%" 2>&1
>> "%OUT%" echo === settings global
%ADB% -s %DEV% shell settings list global >> "%OUT%" 2>&1
>> "%OUT%" echo === settings secure
%ADB% -s %DEV% shell settings list secure >> "%OUT%" 2>&1
>> "%OUT%" echo === getprop
%ADB% -s %DEV% shell getprop >> "%OUT%" 2>&1
>> "%OUT%" echo === display
%ADB% -s %DEV% shell "dumpsys display | grep -iE 'rotation|mirror|flip|override' | head -40" >> "%OUT%" 2>&1
echo Done. Saved to %OUT%
goto menu

:deshacer
>> "%LOG%" echo [%date% %time%] undo
%ADB% -s %DEV% shell cmd package set-home-activity %OLDHOME%
%ADB% -s %DEV% shell settings put global window_animation_scale 1
%ADB% -s %DEV% shell settings put global transition_animation_scale 1
%ADB% -s %DEV% shell settings put global animator_duration_scale 1
%ADB% -s %DEV% shell settings put system user_rotation 0
echo Restored. Projectivy is still installed but no longer the home screen.
goto menu
