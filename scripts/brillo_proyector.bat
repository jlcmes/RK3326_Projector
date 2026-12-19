@echo off
setlocal
rem Ajuste de brillo e imagen del proyector RK3326 (TXCZ).
rem - Retroiluminacion (LED): se guarda y se mantiene al reiniciar.
rem - Gamma/color (testgamma): dura hasta reiniciar. La opcion 6 lo vuelve a aplicar.
rem Opcion 9: valores de fabrica.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=IP del proyector (ej. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
set "CFG=brillo_ultimo.txt"

%ADB% connect %DEV% >nul
%ADB% -s %DEV% root >nul 2>&1
timeout /t 3 /nobreak >nul
%ADB% connect %DEV% >nul
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo NO CONECTA. Revisa que el proyector este en la wifi y con Internet Adb.
  pause
  exit /b 1
)

:menu
echo.
echo ===== BRILLO PROYECTOR %DEV% =====
echo  1 - Ver valores actuales
echo  2 - Retroiluminacion al maximo [255] - se guarda
echo  3 - Retroiluminacion a un valor [0-255] - se guarda
echo  4 - Imagen mas clara: gamma 1.8, blanco neutro
echo  5 - Imagen muy clara: gamma 1.6, brillo 60
echo  6 - Gamma personalizado / volver a aplicar el ultimo
echo  9 - Restaurar valores de fabrica
echo  0 - Salir
set "OP="
set /p "OP=Elige opcion: "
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
echo Retroiluminacion [0-255, fabrica 102]:
%ADB% -s %DEV% shell settings get system screen_brightness
echo Ajustes de imagen guardados:
%ADB% -s %DEV% shell "getprop | grep -E 'vendor.(brightness|contrast|saturation|hue|color).main'"
if exist "%CFG%" (
  echo Ultimo gamma aplicado con este script:
  type "%CFG%"
)
goto menu

:lmax
set "V=255"
goto setluz

:lval
set "V="
set /p "V=Valor 0-255 [fabrica 102]: "
if "%V%"=="" goto menu

:setluz
%ADB% -s %DEV% shell settings put system screen_brightness_mode 0
%ADB% -s %DEV% shell settings put system screen_brightness %V%
echo Retroiluminacion puesta a %V%.
echo Si el ventilador suena mucho mas o el proyector se calienta, baja el valor.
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
if defined G echo Ultimo aplicado: %G%
set "B="
set "T="
set /p "B=Brillo de imagen [30-70, Intro = repetir el ultimo]: "
if "%B%"=="" (
  if defined G goto gamma
  goto menu
)
set /p "T=Gamma objetivo [1.4-2.2, fabrica 2.2]: "
if "%T%"=="" set "T=1.8"
set "G=--wb_r 1.0 --wb_g 1.0 --wb_b 1.0 --contrast 58 --brightness %B% --saturation 80 --hue 45 --target_gamma %T% --native_gamma 3"

:gamma
%ADB% -s %DEV% shell testgamma %G% >nul 2>&1
if errorlevel 1 (
  echo No se pudo aplicar. Hace falta root: apaga y enciende Internet Adb y repite.
  goto menu
)
> "%CFG%" echo %G%
echo Aplicado. Dura hasta reiniciar: despues, usa la opcion 6 e Intro para repetirlo.
goto menu

:fabrica
%ADB% -s %DEV% shell settings put system screen_brightness 102
%ADB% -s %DEV% shell sh /system/bin/testgammatx.sh >nul 2>&1
if exist "%CFG%" del "%CFG%"
echo Valores de fabrica restaurados.
goto menu
