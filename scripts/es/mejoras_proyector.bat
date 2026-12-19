@echo off
setlocal EnableDelayedExpansion
rem Mejoras del proyector RK3326 (TXCZ). Todo reversible con la opcion 9.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=IP del proyector (ej. 192.168.1.50): "
set "DEV=%IP%:5555"
set "LOG=mejoras_proyector_log.txt"
set "OUT=ajustes_proyector.txt"
set "OLDHOME=com.shzhtxcz.txbox.launcher/com.shzhtxcz.txbox.SplashActivity"

set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"

%ADB% connect %DEV%
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo NO CONECTA. Revisa que el proyector este en la wifi y con Internet Adb.
  pause
  exit /b 1
)

:menu
echo.
echo ===== MEJORAS PROYECTOR %DEV% =====
echo  1 - Instalar Projectivy (pon el .apk o .apkm en la carpeta "apps")
echo  2 - Poner Projectivy como pantalla de inicio
echo  3 - Menus mas rapidos (animaciones a 0.5x)
echo  4 - PROBAR giro 180 grados (para colgarlo del techo)
echo  5 - Volcar ajustes del sistema para Claude (solo lectura)
echo  9 - DESHACER todo (escritorio original, animaciones y giro normales)
echo  0 - Salir
set "OP="
set /p "OP=Elige opcion: "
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
  echo No hay ningun .apk ni .apkm en la carpeta "apps". Descargalo y vuelve a probar.
  goto menu
)
echo Instalando !F! ...
>> "%LOG%" echo [%date% %time%] instalar !F!
if /i "!F:~-5!"==".apkm" (
  if exist "apps\_tmp" rmdir /s /q "apps\_tmp"
  copy /y "!F!" "apps\_tmp.zip" >nul
  powershell -NoProfile -Command "Expand-Archive -Force 'apps\_tmp.zip' 'apps\_tmp'"
  del "apps\_tmp.zip"
  set "LISTA="
  for %%S in (apps\_tmp\*.apk) do set "LISTA=!LISTA! "%%S""
  if not defined LISTA (
    echo El .apkm no se pudo abrir. Descarga la version .apk normal si existe.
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
  echo Projectivy no esta instalado. Usa antes la opcion 1.
  goto menu
)
set "COMP="
for /f "tokens=*" %%L in ('%ADB% -s %DEV% shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME !PPKG!') do set "COMP=%%L"
echo Componente encontrado: !COMP!
echo !COMP! | find "/" >nul
if errorlevel 1 (
  echo No encuentro la pantalla de inicio de Projectivy. Abrelo una vez en el proyector y repite.
  goto menu
)
>> "%LOG%" echo [%date% %time%] home !COMP!
%ADB% -s %DEV% shell cmd package set-home-activity !COMP!
echo Pulsa el boton Inicio del mando para comprobarlo.
goto menu

:anim
>> "%LOG%" echo [%date% %time%] animaciones 0.5
%ADB% -s %DEV% shell settings put global window_animation_scale 0.5
%ADB% -s %DEV% shell settings put global transition_animation_scale 0.5
%ADB% -s %DEV% shell settings put global animator_duration_scale 0.5
echo Hecho.
goto menu

:giro
>> "%LOG%" echo [%date% %time%] giro 180
%ADB% -s %DEV% shell settings put system accelerometer_rotation 0
%ADB% -s %DEV% shell settings put system user_rotation 2
echo Mira la imagen del menu y la del HDMI. Si no ha girado o se ve mal, usa la opcion 9.
goto menu

:volcar
echo Volcando ajustes...
> "%OUT%" echo AJUSTES PROYECTOR %DEV%
>> "%OUT%" echo === settings system
%ADB% -s %DEV% shell settings list system >> "%OUT%" 2>&1
>> "%OUT%" echo === settings global
%ADB% -s %DEV% shell settings list global >> "%OUT%" 2>&1
>> "%OUT%" echo === settings secure
%ADB% -s %DEV% shell settings list secure >> "%OUT%" 2>&1
>> "%OUT%" echo === getprop
%ADB% -s %DEV% shell getprop >> "%OUT%" 2>&1
>> "%OUT%" echo === pantalla
%ADB% -s %DEV% shell "dumpsys display | grep -iE 'rotation|mirror|flip|override' | head -40" >> "%OUT%" 2>&1
echo Listo. Envia a Claude el archivo %OUT%
goto menu

:deshacer
>> "%LOG%" echo [%date% %time%] deshacer
%ADB% -s %DEV% shell cmd package set-home-activity %OLDHOME%
%ADB% -s %DEV% shell settings put global window_animation_scale 1
%ADB% -s %DEV% shell settings put global transition_animation_scale 1
%ADB% -s %DEV% shell settings put global animator_duration_scale 1
%ADB% -s %DEV% shell settings put system user_rotation 0
echo Restaurado. Projectivy sigue instalado pero ya no es la pantalla de inicio.
goto menu
