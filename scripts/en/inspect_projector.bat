@echo off
setlocal
rem Projector inspection (suspicious apps, permissions, connections). READ ONLY: changes nothing.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "OUT=projector_inspection.txt"

set "ADB=adb"
if exist "%~dp0adb.exe" set "ADB=%~dp0adb.exe"

"%ADB%" connect %DEV%
"%ADB%" -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo CANNOT CONNECT. Check the projector is on Wi-Fi with Internet Adb enabled.
  pause
  exit /b 1
)

echo Collecting data, this takes a couple of minutes...
> "%OUT%" echo PROJECTOR INSPECTION %DEV%

call :run "getprop ro.secure; getprop ro.adb.secure; getprop ro.debuggable"
call :run "settings get secure enabled_accessibility_services"
call :run "pm list packages -i -f | grep -iE 'shzhtxcz|sszztxr|oranth|itvbox|aispeech|bozee|rockchip'"

for %%P in (com.oranth.accessibility com.sszztxr.oott com.sszztxr.app com.shzhtxcz.txbox com.aispeech.tvui com.bozee.usbdisplay com.rockchip.itvbox) do (
  call :run "dumpsys package %%P | grep -E 'versionName|codePath|firstInstallTime|lastUpdateTime|installerPackageName|android.permission.[A-Z_]*: granted=true|BOOT_COMPLETED|AccessibilityService|Service}' | head -60"
)

call :run "ls -la /system/bin /system/xbin /vendor/bin /system_ext/bin /odm/bin 2>/dev/null | grep -iE '12138|daemon|txcz|proxy'"
call :run "ls -la /data/adb /data/local/tmp 2>&1 | head -40"
call :run "getprop | grep -iE 'init.svc|txcz|daemon' | head -80"
call :run "cat /proc/net/tcp /proc/net/tcp6"
call :run "cat /proc/net/udp | head -40"
call :run "ps -A -o USER,PID,PPID,NAME | grep -vE ' \[|kworker'"

echo.
echo DONE. Results saved in %OUT%
pause
exit /b 0

:run
>> "%OUT%" echo.
>> "%OUT%" echo === %1
"%ADB%" -s %DEV% shell "%~1" >> "%OUT%" 2>&1
exit /b 0
