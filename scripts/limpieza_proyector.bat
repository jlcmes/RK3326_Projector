@echo off
setlocal
rem Limpieza reversible del proyector RK3326 (TXCZ).
rem Solo desactiva apps (pm disable-user). Se deshace con la opcion 3 o con un reset de fabrica.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=IP del proyector (ej. 192.168.1.50): "
set "DEV=%IP%:5555"
set "LOG=limpieza_proyector_log.txt"

set "ADB=adb"
if exist "%~dp0adb.exe" set "ADB=%~dp0adb.exe"

set "NIVEL1=com.aispeech.tvui com.sszztxr.oott com.shzhtxcz.txcz.test com.rockchip.devicetest"
set "NIVEL2=com.shzhtxcz.txbox"

"%ADB%" connect %DEV%
"%ADB%" -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo NO CONECTA. Revisa que el proyector este en la wifi y con Internet Adb.
  pause
  exit /b 1
)

:menu
echo.
echo ===== LIMPIEZA PROYECTOR %DEV% =====
echo  1 - Nivel 1: asistente de voz, actualizador OTA y apps de prueba
echo  2 - Nivel 2: desactivar txbox (el instalador). Haz antes el nivel 1
echo  3 - DESHACER todo (reactivar las apps)
echo  4 - Ver estado
echo  5 - Salir
set "OP="
set /p "OP=Elige opcion: "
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
echo Se desactivara %NIVEL2%. Despues reinicia el proyector y comprueba
echo mando, keystone, enfoque, fuente HDMI y pantalla de inicio.
echo Si algo falla, vuelve a este script y elige 3 (deshacer).
set "OK="
set /p "OK=Escribe SI para continuar: "
if /i not "%OK%"=="SI" goto menu
for %%P in (%NIVEL2%) do call :off %%P
goto estado

:undo
for %%P in (%NIVEL1% %NIVEL2%) do call :on %%P
goto estado

:estado
echo.
echo Apps desactivadas ahora mismo:
"%ADB%" -s %DEV% shell pm list packages -d
echo.
echo Comprobando que itvbox no ha vuelto:
"%ADB%" -s %DEV% shell "pm list packages | grep -i itvbox || echo   itvbox no esta instalado"
goto menu

:off
echo Desactivando %1
>> "%LOG%" echo [%date% %time%] disable %1
"%ADB%" -s %DEV% shell am force-stop %1 >> "%LOG%" 2>&1
"%ADB%" -s %DEV% shell pm disable-user --user 0 %1 >> "%LOG%" 2>&1
exit /b 0

:on
echo Reactivando %1
>> "%LOG%" echo [%date% %time%] enable %1
"%ADB%" -s %DEV% shell pm enable %1 >> "%LOG%" 2>&1
exit /b 0
