@echo off
setlocal
rem Brightness and picture tuning for the RK3326 (TXCZ) projector.
rem - Backlight (LED): saved, survives reboots.
rem - Gamma/colour (testgamma): lasts until reboot. Option 6 re-applies it.
rem Option 9: factory values.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
set "CFG=brightness_last.txt"

%ADB% connect %DEV% >nul
%ADB% -s %DEV% root >nul 2>&1
timeout /t 3 /nobreak >nul
%ADB% connect %DEV% >nul
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo CANNOT CONNECT. Check the projector is on Wi-Fi with Internet Adb enabled.
  pause
  exit /b 1
)

:menu
echo.
echo ===== PROJECTOR BRIGHTNESS %DEV% =====
echo  1 - Show current values
echo  2 - Backlight to maximum [255] - saved
echo  3 - Backlight to a value [0-255] - saved
echo  4 - Brighter picture: gamma 1.8, neutral white
echo  5 - Much brighter picture: gamma 1.6, brightness 60
echo  6 - Custom gamma / re-apply the last one
echo  9 - Restore factory values
echo  0 - Exit
set "OP="
set /p "OP=Choose option: "
if "%OP%"=="1" goto ver
if "%OP%"=="2" goto lmax
if "%OP%"=="3" goto lval
if "%OP%"=="4" goto clara
if "%OP%"=="5" goto muyclara
if "%OP%"=="6" goto perso
if "%OP%"=="9" goto fabrica
if "%OP%"=="0" exit /b 0
goto menu

:ver
echo.
echo Backlight [0-255, factory 102]:
%ADB% -s %DEV% shell settings get system screen_brightness
echo Saved picture settings:
%ADB% -s %DEV% shell "getprop | grep -E 'vendor.(brightness|contrast|saturation|hue|color).main'"
if exist "%CFG%" (
  echo Last gamma applied with this script:
  type "%CFG%"
)
goto menu

:lmax
set "V=255"
goto setluz

:lval
set "V="
set /p "V=Value 0-255 [factory 102]: "
if "%V%"=="" goto menu

:setluz
%ADB% -s %DEV% shell settings put system screen_brightness_mode 0
%ADB% -s %DEV% shell settings put system screen_brightness %V%
echo Backlight set to %V%.
echo If the fan gets much louder or the projector gets hot, lower the value.
goto menu

:clara
set "G=--wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 58 --brightness 55 --saturation 80 --hue 45 --target_gamma 1.8 --native_gamma 3"
goto gamma

:muyclara
set "G=--wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 55 --brightness 60 --saturation 80 --hue 45 --target_gamma 1.6 --native_gamma 3"
goto gamma

:perso
set "G="
if exist "%CFG%" set /p G=<"%CFG%"
if defined G echo Last applied: %G%
set "B="
set "T="
set /p "B=Picture brightness [30-70, Enter = repeat the last one]: "
if "%B%"=="" (
  if defined G goto gamma
  goto menu
)
set /p "T=Target gamma [1.4-2.2, factory 2.2]: "
if "%T%"=="" set "T=1.8"
set "G=--wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 58 --brightness %B% --saturation 80 --hue 45 --target_gamma %T% --native_gamma 3"

:gamma
%ADB% -s %DEV% shell testgamma %G% >nul 2>&1
if errorlevel 1 (
  echo Could not apply. Root is needed: toggle Internet Adb off and on and retry.
  goto menu
)
> "%CFG%" echo %G%
echo Applied. Lasts until reboot: afterwards use option 6 and Enter to repeat it.
goto menu

:fabrica
%ADB% -s %DEV% shell settings put system screen_brightness 102
%ADB% -s %DEV% shell sh /system/bin/testgammatx.sh >nul 2>&1
if exist "%CFG%" del "%CFG%"
echo Factory values restored.
goto menu
