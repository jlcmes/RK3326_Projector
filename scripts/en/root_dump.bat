@echo off
setlocal
rem Full root dump of the RK3326 (TXCZ) projector. READ ONLY.
rem Needs: projector on Wi-Fi with Internet Adb, and about 4 GB free (12 GB with the full disk dump).
cd /d "%~dp0"
set "IP="
if not "%~1"=="" set "IP=%~1"
if "%IP%"=="" set /p "IP=Projector IP (e.g. 192.168.1.50): "
set "DEV=%IP%:5555"
set "ADB=adb"
if exist "adb.exe" set "ADB=adb.exe"
for /f "tokens=1-3 delims=/-. " %%a in ("%date%") do set "HOY=%%c%%b%%a"
set "D=dump_%HOY%"
if not exist "%D%" mkdir "%D%"
set "INFO=%D%\info.txt"
set "HASH=%D%\hashes.txt"

echo ===== 1. Connecting and requesting root =====
%ADB% connect %DEV%
%ADB% -s %DEV% root
timeout /t 5 /nobreak >nul
for /l %%i in (1,1,6) do (
  %ADB% connect %DEV% >nul 2>&1
  %ADB% -s %DEV% shell echo ok >nul 2>&1 && goto conectado
  timeout /t 3 /nobreak >nul
)
echo Did not reconnect after requesting root. Toggle Internet Adb off and on and retry.
pause
exit /b 1

:conectado
%ADB% -s %DEV% shell id > "%D%\_id.txt" 2>&1
type "%D%\_id.txt"
findstr /c:"uid=0(root)" "%D%\_id.txt" >nul
if errorlevel 1 (
  echo.
  echo NO ROOT. Nothing was touched. Check the message above.
  pause
  exit /b 1
)
echo ROOT OK.

echo.
echo ===== 2. System information [text] =====
> "%INFO%" echo ROOT DUMP %DEV% - %date% %time%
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
echo ===== 3. Small bundle for analysis [tar] =====
echo   - /data/adb ...
%ADB% -s %DEV% exec-out "tar -cf - /data/adb 2>/dev/null" > "%D%\data_adb.tar"
echo   - init boot scripts ...
%ADB% -s %DEV% exec-out "tar -cf - /system/etc/init /vendor/etc/init /odm/etc/init /system_ext/etc/init /system/etc/*.rc /vendor/etc/*.rc 2>/dev/null" > "%D%\init_rc.tar"
echo   - TXCZ and suspicious apps ...
%ADB% -s %DEV% exec-out "tar -cf - $(pm list packages -f -u | grep -iE 'shzhtxcz|sszztxr|oranth|aispeech|bozee|itvbox|rockchip.devicetest' | sed -e 's/^package://' -e 's/=[^=]*$//') 2>/dev/null" > "%D%\apks_txcz.tar"
echo   - system package list ...
%ADB% -s %DEV% exec-out "tar -cf - /data/system/packages.xml /data/system/packages.list 2>/dev/null" > "%D%\system_packages.tar"

echo.
echo ===== 4. Partitions [.img images, without userdata] =====
echo This takes a while: the super partition is about 2.4 GB. Over Wi-Fi, 15 to 40 minutes.
> "%HASH%" echo PARTITION  SHA256_PROJECTOR  SHA256_PC  RESULT
%ADB% -s %DEV% shell ls /dev/block/by-name > "%D%\_parts.txt"
for /f "usebackq tokens=*" %%P in ("%D%\_parts.txt") do call :particion %%P

echo.
echo ===== 5. Bootloader area [first 16 MB] =====
for /f "tokens=*" %%M in ('%ADB% -s %DEV% shell "readlink -f /dev/block/by-name/super | sed 's/p[0-9]*$//'"') do set "DISCO=%%M"
echo Disk: %DISCO%
%ADB% -s %DEV% exec-out "dd if=%DISCO% bs=1048576 count=16 2>/dev/null" > "%D%\boot_area_16MB.img"

echo.
set "TODO="
set /p "TODO=ALSO dump the whole disk, about 7.5 GB, 30-90 min? Best possible backup. (Y/N): "
if /i "%TODO%"=="Y" (
  echo Dumping the whole %DISCO%...
  %ADB% -s %DEV% exec-out "dd if=%DISCO% bs=4194304 2>/dev/null" > "%D%\emmc_full.img"
  call :comprobar emmc_full %DISCO%
)

del "%D%\_id.txt" "%D%\_parts.txt" 2>nul
echo.
echo ================================================================
echo  FINISHED. Everything is in the folder %D%
echo.
echo  For analysis, these small files are enough:
echo    info.txt, hashes.txt, data_adb.tar, init_rc.tar,
echo    apks_txcz.tar and system_packages.tar
echo  Keep the .img files on a disk: they are your backup.
echo.
echo  Do NOT open or run anything from data_adb.tar or apks_txcz.tar:
echo  they may contain the malware. Your antivirus may delete them.
echo.
echo  Now: turn off Internet Adb, forget the Wi-Fi on the projector
echo  and change your router password.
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
  echo   [skipped] userdata: your data and apps, encrypted
  >> "%HASH%" echo %1  -  -  SKIPPED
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
  echo      OK - copy verified
  >> "%HASH%" echo %1  %HD%  %HP%  OK
) else (
  echo      ERROR - copy does not match. Run the script again later.
  >> "%HASH%" echo %1  %HD%  %HP%  ERROR
)
exit /b 0
