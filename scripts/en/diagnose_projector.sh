#!/bin/bash
# RK3326 projector diagnosis. READ ONLY: changes nothing.
cd "$(dirname "$0")" || exit 1
IP="$1"
[ -z "$IP" ] && read -rp "Projector IP (e.g. 192.168.1.50): " IP
DEV="$IP:5555"
OUT="projector_report.txt"
ADB=adb
[ -x ./adb ] && ADB=./adb
command -v "$ADB" >/dev/null || { echo "adb not found (sudo apt install adb)"; exit 1; }

echo "Connecting to $DEV ..."
"$ADB" connect "$DEV"
read -rp "If the projector asks for authorization, accept it and press Enter... "
if ! "$ADB" -s "$DEV" shell echo ok >/dev/null 2>&1; then
  echo "CANNOT CONNECT. Check the message above."
  "$ADB" devices
  exit 1
fi

run() { { echo; echo "=== $*"; "$ADB" -s "$DEV" shell "$@"; } >>"$OUT" 2>&1 </dev/null; }

echo "Collecting data..."
echo "PROJECTOR REPORT $DEV" >"$OUT"
for p in ro.product.device ro.product.model ro.board.platform ro.build.display.id ro.build.type ro.product.cpu.abilist; do
  run getprop "$p"
done
run id
run cat /proc/meminfo
run df -h /data
run wm size
run pm list packages -s
run pm list packages -3
run pm list packages -d
run cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN
run dumpsys meminfo -s
run ps -A -o USER,PID,RSS,NAME
echo "DONE. Results saved in $OUT"
