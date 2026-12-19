@echo off
setlocal
rem RK3326 projector diagnosis. READ ONLY: changes nothing.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "OUT=projector_report.txt"

set "ADB=adb"
if exist "%~dp0adb.exe" set "ADB=%~dp0adb.exe"
"%ADB%" version >nul 2>&1
if errorlevel 1 (
  echo adb not found. Copy this file into the platform-tools folder.
  pause
  exit /b 1
)

echo Connecting to %DEV% ...
"%ADB%" connect %DEV%
echo If the projector asks to allow debugging, accept it now.
pause
"%ADB%" -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo.
  echo CANNOT CONNECT. Check the message above.
  "%ADB%" devices
  pause
  exit /b 1
)

echo Collecting data...
> "%OUT%" echo PROJECTOR REPORT %DEV%
call :run getprop ro.product.device
call :run getprop ro.product.model
call :run getprop ro.board.platform
call :run getprop ro.build.display.id
call :run getprop ro.build.type
call :run getprop ro.product.cpu.abilist
call :run id
call :run cat /proc/meminfo
call :run df -h /data
call :run wm size
call :run pm list packages -s
call :run pm list packages -3
call :run pm list packages -d
call :run cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN
call :run dumpsys meminfo -s
call :run ps -A -o USER,PID,RSS,NAME

echo.
echo DONE. Results saved in %OUT%
pause
exit /b 0

:run
>> "%OUT%" echo.
>> "%OUT%" echo === %*
"%ADB%" -s %DEV% shell %* >> "%OUT%" 2>&1
exit /b 0
