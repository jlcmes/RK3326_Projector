@echo off
setlocal EnableDelayedExpansion
rem Verificacion del proyector RK3326 (TXCZ).
rem 1a vez: guarda el estado limpio (apps instaladas y desactivadas).
rem Siguientes veces: compara, avisa de apps nuevas y vuelve a desactivar lo reactivado.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=IP del proyector (ej. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
set "BASE=base_paquetes.txt"
set "BASED=base_desactivadas.txt"
for /f "tokens=1-3 delims=/-. " %%a in ("%date%") do set "HOY=%%c%%b%%a"
set "INF=verificacion_%HOY%.txt"

%ADB% connect %DEV%
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo NO CONECTA. Revisa que el proyector este en la wifi y con Internet Adb.
  pause
  exit /b 1
)

%ADB% -s %DEV% shell pm list packages > _actual.txt
%ADB% -s %DEV% shell pm list packages -d > _actual_d.txt

if not exist "%BASE%" (
  copy /y _actual.txt "%BASE%" >nul
  copy /y _actual_d.txt "%BASED%" >nul
  del _actual.txt _actual_d.txt
  echo.
  echo Estado limpio guardado en %BASE% y %BASED%.
  echo Haz esto SOLO despues de la limpieza. Para rehacerlo, borra esos dos archivos.
  pause
  exit /b 0
)

> "%INF%" echo VERIFICACION PROYECTOR %DEV% - %date% %time%
set "ALERTA=0"

echo.
echo [1] Apps nuevas respecto al estado limpio:
>> "%INF%" echo.
>> "%INF%" echo [1] Apps nuevas:
findstr /v /x /l /i /g:"%BASE%" _actual.txt > _nuevas.txt
set "N=0"
for /f "usebackq tokens=2 delims=:" %%P in ("_nuevas.txt") do (
  set /a N+=1
  set "ALERTA=1"
  echo    NUEVA: %%P
  >> "%INF%" echo    NUEVA: %%P
)
if !N!==0 (
  echo    Ninguna. OK
  >> "%INF%" echo    Ninguna
) else (
  for /f "usebackq tokens=2 delims=:" %%P in ("_nuevas.txt") do call :preguntar %%P
)

echo.
echo [2] Apps que deberian estar desactivadas:
>> "%INF%" echo.
>> "%INF%" echo [2] Reactivadas:
for %%A in ("%BASED%") do set "TAM=%%~zA"
if "!TAM!"=="0" (
  echo    No habia ninguna desactivada en el estado limpio.
) else (
  for %%A in (_actual_d.txt) do set "TAMA=%%~zA"
  if "!TAMA!"=="0" (copy /y "%BASED%" _reactivadas.txt >nul) else (findstr /v /x /l /i /g:_actual_d.txt "%BASED%" > _reactivadas.txt)
  set "R=0"
  %ADB% -s %DEV% shell pm list packages -e > _activas.txt
  for /f "usebackq tokens=2 delims=:" %%P in ("_reactivadas.txt") do (
    findstr /x /l /i /c:"package:%%P" _activas.txt >nul
    if errorlevel 1 (
      echo    %%P ya no esta instalada. OK
      >> "%INF%" echo    Desinstalada, sin riesgo: %%P
    ) else (
      set /a R+=1
      set "ALERTA=1"
      echo    REACTIVADA: %%P - desactivando otra vez
      >> "%INF%" echo    REACTIVADA y desactivada de nuevo: %%P
      %ADB% -s %DEV% shell am force-stop %%P >nul 2>&1
      %ADB% -s %DEV% shell pm disable-user --user 0 %%P >nul 2>&1
    )
  )
  if !R!==0 (
    echo    Todas siguen desactivadas. OK
    >> "%INF%" echo    Ninguna
  )
)

echo.
echo [3] Proxy conocido (itvbox):
>> "%INF%" echo.
>> "%INF%" echo [3] itvbox:
findstr /i "itvbox" _actual.txt >nul
if errorlevel 1 (
  echo    No esta. OK
  >> "%INF%" echo    No esta
) else (
  set "ALERTA=1"
  echo    HA VUELTO. Quitandolo...
  >> "%INF%" echo    HA VUELTO - desinstalado
  %ADB% -s %DEV% shell pm uninstall --user 0 com.rockchip.itvbox
)

echo.
echo [4] Servicios de accesibilidad activos:
>> "%INF%" echo.
>> "%INF%" echo [4] Accesibilidad:
%ADB% -s %DEV% shell settings get secure enabled_accessibility_services > _acc.txt
type _acc.txt
type _acc.txt >> "%INF%"
findstr /x /i "null" _acc.txt >nul
if errorlevel 1 (
  set "ALERTA=1"
  echo    ATENCION: hay alguno activo. Revisa si es tuyo, por ejemplo Projectivy.
)

echo.
echo [5] Conexiones de red abiertas (busca puertos raros como 9000):
>> "%INF%" echo.
>> "%INF%" echo [5] Conexiones:
%ADB% -s %DEV% shell "netstat -tn 2>/dev/null || cat /proc/net/tcp /proc/net/tcp6" > _net.txt
type _net.txt
type _net.txt >> "%INF%"
findstr ":9000 " _net.txt >nul
if not errorlevel 1 (
  set "ALERTA=1"
  echo    ATENCION: conexion en el puerto 9000, tipico del proxy.
)

del _actual.txt _actual_d.txt _nuevas.txt _reactivadas.txt _activas.txt _acc.txt _net.txt 2>nul

echo.
if "!ALERTA!"=="0" (
  echo RESULTADO: todo en orden.
  >> "%INF%" echo RESULTADO: todo en orden
) else (
  echo RESULTADO: hay avisos. Revisa arriba o manda %INF% a Claude.
  >> "%INF%" echo RESULTADO: hay avisos
)
echo Informe guardado en %INF%
pause
exit /b 0

:preguntar
set "R2="
set /p "R2=   Quitar %1 ? (S/N): "
if /i "!R2!"=="S" (
  %ADB% -s %DEV% shell pm uninstall --user 0 %1
  >> "%INF%" echo    Quitada: %1
) else (
  >> "%INF%" echo    Conservada: %1
)
exit /b 0
