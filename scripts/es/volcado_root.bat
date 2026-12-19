@echo off
setlocal
rem Volcado completo del proyector RK3326 (TXCZ) con root. SOLO LECTURA.
rem Necesita: proyector en la wifi con Internet Adb, y unos 4 GB libres (12 GB con el volcado entero).
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=IP del proyector (ej. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
for /f "tokens=1-3 delims=/-. " %%a in ("%date%") do set "HOY=%%c%%b%%a"
set "D=volcado_%HOY%"
if not exist "%D%" mkdir "%D%"
set "INFO=%D%\info.txt"
set "HASH=%D%\hashes.txt"

echo ===== 1. Conectando y pidiendo root =====
%ADB% connect %DEV%
%ADB% -s %DEV% root
timeout /t 5 /nobreak >nul
for /l %%i in (1,1,6) do (
  %ADB% connect %DEV% >nul 2>&1
  %ADB% -s %DEV% shell echo ok >nul 2>&1 && goto conectado
  timeout /t 3 /nobreak >nul
)
echo No vuelve a conectar tras pedir root. Apaga y enciende Internet Adb y repite.
pause
exit /b 1

:conectado
%ADB% -s %DEV% shell id > "%D%\_id.txt" 2>&1
type "%D%\_id.txt"
findstr /c:"uid=0(root)" "%D%\_id.txt" >nul
if errorlevel 1 (
  echo.
  echo NO HAY ROOT. No se ha tocado nada. Pasale a Claude el mensaje de arriba.
  pause
  exit /b 1
)
echo ROOT OK.

echo.
echo ===== 2. Informacion del sistema [texto] =====
> "%INFO%" echo VOLCADO ROOT %DEV% - %date% %time%
call :info "id"
call :info "cat /proc/cmdline"
call :info "cat /proc/partitions"
call :info "ls -l /dev/block/by-name/"
call :info "readlink -f /dev/block/by-name/super"
call :info "mount"
call :info "getprop"
call :info "ps -A -o USER,PID,PPID,RSS,NAME,ARGS"
call :info "netstat -tunp 2>/dev/null || cat /proc/net/tcp /proc/net/tcp6 /proc/net/udp"
call :info "iptables -S; ip6tables -S"
call :info "ls -laR /data/adb 2>&1 | head -500"
call :info "lsattr -R /data/adb 2>&1 | head -300"
call :info "find / -xdev \( -iname '*12138*' -o -iname '*txcz*' -o -iname '*proxy*' \) 2>/dev/null"
call :info "find /data /system /vendor /odm /system_ext -xdev -iname '*12138*' 2>/dev/null"
call :info "ls -la /system/bin /system/xbin /vendor/bin 2>/dev/null"
call :info "pm list packages -f -i -u"
call :info "pm list packages -d"
call :info "settings list global; settings list system; settings list secure"
call :info "ls -la /system/etc/init /vendor/etc/init /odm/etc/init /system_ext/etc/init 2>/dev/null"
call :info "crontab -l 2>&1; ls -la /data/local /data/local/tmp /data/misc 2>&1"

echo.
echo ===== 3. Paquete pequeno para analizar [tar] =====
echo   - /data/adb ...
%ADB% -s %DEV% exec-out "tar -cf - /data/adb 2>/dev/null" > "%D%\data_adb.tar"
echo   - scripts de arranque init ...
%ADB% -s %DEV% exec-out "tar -cf - /system/etc/init /vendor/etc/init /odm/etc/init /system_ext/etc/init /system/etc/*.rc /vendor/etc/*.rc 2>/dev/null" > "%D%\init_rc.tar"
echo   - apps TXCZ y sospechosas ...
%ADB% -s %DEV% exec-out "tar -cf - $(pm list packages -f -u | grep -iE 'shzhtxcz|sszztxr|oranth|aispeech|bozee|itvbox|rockchip.devicetest' | sed -e 's/^package://' -e 's/=[^=]*$//') 2>/dev/null" > "%D%\apks_txcz.tar"
echo   - lista de paquetes del sistema ...
%ADB% -s %DEV% exec-out "tar -cf - /data/system/packages.xml /data/system/packages.list 2>/dev/null" > "%D%\packages_sistema.tar"

echo.
echo ===== 4. Particiones [imagenes .img, sin userdata] =====
echo Esto tarda: la particion super ocupa unos 2,4 GB. Por wifi, de 15 a 40 minutos.
> "%HASH%" echo PARTICION  SHA256_PROYECTOR  SHA256_PC  RESULTADO
%ADB% -s %DEV% shell ls /dev/block/by-name > "%D%\_parts.txt"
for /f "usebackq tokens=*" %%P in ("%D%\_parts.txt") do call :particion %%P

echo.
echo ===== 5. Zona del cargador de arranque [primeros 16 MB] =====
for /f "tokens=*" %%M in ('%ADB% -s %DEV% shell "readlink -f /dev/block/by-name/super | sed 's/p[0-9]*$//'"') do set "DISCO=%%M"
echo Disco: %DISCO%
%ADB% -s %DEV% exec-out "dd if=%DISCO% bs=1048576 count=16 2>/dev/null" > "%D%\zona_arranque_16MB.img"

echo.
set "TODO="
set /p "TODO=Volcar ADEMAS el disco entero, unos 7,5 GB, 30-90 min? Mejor copia de seguridad posible. (S/N): "
if /i "%TODO%"=="S" (
  echo Volcando %DISCO% entero...
  %ADB% -s %DEV% exec-out "dd if=%DISCO% bs=4194304 2>/dev/null" > "%D%\emmc_completa.img"
  call :comprobar emmc_completa %DISCO%
)

del "%D%\_id.txt" "%D%\_parts.txt" 2>nul
echo.
echo ================================================================
echo  TERMINADO. Todo esta en la carpeta %D%
echo.
echo  Para Claude, sube SOLO estos, que son pequenos:
echo    info.txt, hashes.txt, data_adb.tar, init_rc.tar,
echo    apks_txcz.tar y packages_sistema.tar
echo  Los .img guardalos en un disco: son tu copia de seguridad.
echo.
echo  NO abras ni ejecutes nada de data_adb.tar ni de apks_txcz.tar:
echo  pueden contener el malware. Si el antivirus los borra, avisa.
echo.
echo  Ahora: apaga Internet Adb, olvida la wifi en el proyector
echo  y cambia la contrasena del router.
echo ================================================================
pause
exit /b 0

:info
>> "%INFO%" echo.
>> "%INFO%" echo === %1
%ADB% -s %DEV% shell "%~1" >> "%INFO%" 2>&1
exit /b 0

:particion
if /i "%1"=="userdata" (
  echo   [omitida] userdata: tus datos y apps, cifrados
  >> "%HASH%" echo %1  -  -  OMITIDA
  exit /b 0
)
echo   %1 ...
%ADB% -s %DEV% exec-out "dd if=/dev/block/by-name/%1 bs=4194304 2>/dev/null" > "%D%\%1.img"
call :comprobar %1 /dev/block/by-name/%1
exit /b 0

:comprobar
set "HD="
set "HP="
for /f "tokens=1" %%H in ('%ADB% -s %DEV% shell sha256sum %2') do set "HD=%%H"
for /f "tokens=*" %%H in ('certutil -hashfile "%D%\%1.img" SHA256 ^| findstr /v ":"') do set "HP=%%H"
set "HP=%HP: =%"
if /i "%HD%"=="%HP%" (
  echo      OK - copia verificada
  >> "%HASH%" echo %1  %HD%  %HP%  OK
) else (
  echo      ERROR - la copia no coincide. Repite el script mas tarde.
  >> "%HASH%" echo %1  %HD%  %HP%  ERROR
)
exit /b 0
