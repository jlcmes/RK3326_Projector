@echo off
setlocal EnableDelayedExpansion
rem Verification of the RK3326 (TXCZ) projector.
rem First run: saves the clean baseline (installed and disabled apps).
rem Later runs: compares, reports new apps and disables again anything re-enabled.
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
set "BASE=baseline_packages.txt"
set "BASED=baseline_disabled.txt"
for /f "tokens=1-3 delims=/-. " %%a in ("%date%") do set "HOY=%%c%%b%%a"
set "INF=verification_%HOY%.txt"

%ADB% connect %DEV%
%ADB% -s %DEV% shell echo ok >nul 2>&1
if errorlevel 1 (
  echo CANNOT CONNECT. Check the projector is on Wi-Fi with Internet Adb enabled.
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
  echo Clean baseline saved in %BASE% and %BASED%.
  echo Do this ONLY after the cleanup. To redo it, delete those two files.
  pause
  exit /b 0
)

> "%INF%" echo PROJECTOR VERIFICATION %DEV% - %date% %time%
set "ALERTA=0"

echo.
echo [1] New apps compared to the clean baseline:
>> "%INF%" echo.
>> "%INF%" echo [1] New apps:
findstr /v /x /l /i /g:"%BASE%" _actual.txt > _nuevas.txt
set "N=0"
for /f "usebackq tokens=2 delims=:" %%P in ("_nuevas.txt") do (
  set /a N+=1
  set "ALERTA=1"
  echo    NEW: %%P
  >> "%INF%" echo    NEW: %%P
)
if !N!==0 (
  echo    None. OK
  >> "%INF%" echo    None
) else (
  for /f "usebackq tokens=2 delims=:" %%P in ("_nuevas.txt") do call :preguntar %%P
)

echo.
echo [2] Apps that should be disabled:
>> "%INF%" echo.
>> "%INF%" echo [2] Re-enabled:
for %%A in ("%BASED%") do set "TAM=%%~zA"
if "!TAM!"=="0" (
  echo    No apps were disabled in the clean baseline.
) else (
  for %%A in (_actual_d.txt) do set "TAMA=%%~zA"
  if "!TAMA!"=="0" (copy /y "%BASED%" _reactivadas.txt >nul) else (findstr /v /x /l /i /g:_actual_d.txt "%BASED%" > _reactivadas.txt)
  set "R=0"
  %ADB% -s %DEV% shell pm list packages -e > _activas.txt
  for /f "usebackq tokens=2 delims=:" %%P in ("_reactivadas.txt") do (
    findstr /x /l /i /c:"package:%%P" _activas.txt >nul
    if errorlevel 1 (
      echo    %%P is no longer installed. OK
      >> "%INF%" echo    Uninstalled, no risk: %%P
    ) else (
      set /a R+=1
      set "ALERTA=1"
      echo    RE-ENABLED: %%P - disabling again
      >> "%INF%" echo    RE-ENABLED and disabled again: %%P
      %ADB% -s %DEV% shell am force-stop %%P >nul 2>&1
      %ADB% -s %DEV% shell pm disable-user --user 0 %%P >nul 2>&1
    )
  )
  if !R!==0 (
    echo    All still disabled. OK
    >> "%INF%" echo    None
  )
)

echo.
echo [3] Known proxy (itvbox):
>> "%INF%" echo.
>> "%INF%" echo [3] itvbox:
findstr /i "itvbox" _actual.txt >nul
if errorlevel 1 (
  echo    Not present. OK
  >> "%INF%" echo    Not present
) else (
  set "ALERTA=1"
  echo    IT IS BACK. Removing it...
  >> "%INF%" echo    IT WAS BACK - uninstalled
  %ADB% -s %DEV% shell pm uninstall --user 0 com.rockchip.itvbox
)

echo.
echo [4] Active accessibility services:
>> "%INF%" echo.
>> "%INF%" echo [4] Accessibility:
%ADB% -s %DEV% shell settings get secure enabled_accessibility_services > _acc.txt
type _acc.txt
type _acc.txt >> "%INF%"
findstr /x /i "null" _acc.txt >nul
if errorlevel 1 (
  set "ALERTA=1"
  echo    WARNING: one is active. Check whether it is yours, e.g. Projectivy.
)

echo.
echo [5] Open network connections (look for odd ports like 9000):
>> "%INF%" echo.
>> "%INF%" echo [5] Connections:
%ADB% -s %DEV% shell "netstat -tn 2>/dev/null || cat /proc/net/tcp /proc/net/tcp6" > _net.txt
type _net.txt
type _net.txt >> "%INF%"
findstr ":9000 " _net.txt >nul
if not errorlevel 1 (
  set "ALERTA=1"
  echo    WARNING: connection on port 9000, typical of the proxy.
)

del _actual.txt _actual_d.txt _nuevas.txt _reactivadas.txt _activas.txt _acc.txt _net.txt 2>nul

echo.
if "!ALERTA!"=="0" (
  echo RESULT: all good.
  >> "%INF%" echo RESULT: all good
) else (
  echo RESULT: there are warnings. Review above or the file %INF%.
  >> "%INF%" echo RESULT: there are warnings
)
echo Report saved in %INF%
pause
exit /b 0

:preguntar
set "R2="
set /p "R2=   Remove %1 ? (Y/N): "
if /i "!R2!"=="Y" (
  %ADB% -s %DEV% shell pm uninstall --user 0 %1
  >> "%INF%" echo    Removed: %1
) else (
  >> "%INF%" echo    Kept: %1
)
exit /b 0
