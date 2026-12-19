@echo off
setlocal
rem Reversible cleanup of the RK3326 (TXCZ) projector.
rem Only disables apps (pm disable-user). Undo with option 3 or a factory reset.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "LOG=cleanup_log.txt"

set "ADB=adb"
if exist "%~dp0adb.exe" set "ADB=%~dp0adb.exe"

set "NIVEL1=com.aispeech.tvui com.sszztxr.oott com.shzhtxcz.txcz.test com.rockchip.devicetest"
set "NIVEL2=com.shzhtxcz.txbox"

"%ADB%" connect %DEV%
"%ADB%" -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo CANNOT CONNECT. Check the projector is on Wi-Fi with Internet Adb enabled.
  pause
  exit /b 1
)

:menu
echo.
echo ===== PROJECTOR CLEANUP %DEV% =====
echo  1 - Level 1: voice assistant, OTA updater and test apps
echo  2 - Level 2: disable txbox (the installer). Do level 1 first
echo  3 - UNDO everything (re-enable the apps)
echo  4 - Show status
echo  5 - Exit
set "OP="
set /p "OP=Choose option: "
if "%OP%"=="1" goto n1
if "%OP%"=="2" goto n2
if "%OP%"=="3" goto undo
if "%OP%"=="4" goto estado
if "%OP%"=="5" exit /b 0
goto menu

:n1
for %%P in (%NIVEL1%) do call :off %%P
goto estado

:n2
echo.
echo %NIVEL2% will be disabled. Then reboot the projector and check
echo remote, keystone, focus, HDMI source and home screen.
echo If anything breaks, run this script again and choose 3 (undo).
set "OK="
set /p "OK=Type YES to continue: "
if /i not "%OK%"=="YES" goto menu
for %%P in (%NIVEL2%) do call :off %%P
goto estado

:undo
for %%P in (%NIVEL1% %NIVEL2%) do call :on %%P
goto estado

:estado
echo.
echo Apps disabled right now:
"%ADB%" -s %DEV% shell pm list packages -d
echo.
echo Checking that itvbox has not come back:
"%ADB%" -s %DEV% shell "pm list packages | grep -i itvbox || echo   itvbox is not installed"
goto menu

:off
echo Disabling %1
>> "%LOG%" echo [%date% %time%] disable %1
"%ADB%" -s %DEV% shell am force-stop %1 >> "%LOG%" 2>&1
"%ADB%" -s %DEV% shell pm disable-user --user 0 %1 >> "%LOG%" 2>&1
exit /b 0

:on
echo Re-enabling %1
>> "%LOG%" echo [%date% %time%] enable %1
"%ADB%" -s %DEV% shell pm enable %1 >> "%LOG%" 2>&1
exit /b 0
