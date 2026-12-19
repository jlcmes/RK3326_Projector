#!/bin/bash
# Diagnostico del proyector RK3326. SOLO LECTURA: no cambia nada.
cd "$(dirname "$0")" || exit 1
IP="$1"
[ -z "$IP" ] && read -rp "IP del proyector (ej. 192.168.1.50): " IP
DEV="$IP:5555"
OUT="informe_proyector.txt"
ADB=adb
[ -x ./adb ] && ADB=./adb
command -v "$ADB" >/dev/null || { echo "No encuentro adb (sudo apt install adb)"; exit 1; }

echo "Conectando con $DEV ..."
"$ADB" connect "$DEV"
read -rp "Si el proyector pide autorizar, acepta y pulsa Intro... "
if ! "$ADB" -s "$DEV" shell echo ok >/dev/null 2>&1; then
  echo "NO CONECTA. Copia el mensaje de arriba y pasaselo a Claude."
  "$ADB" devices
  exit 1
fi

run() { { echo; echo "=== $*"; "$ADB" -s "$DEV" shell "$@"; } >>"$OUT" 2>&1 </dev/null; }

echo "Recogiendo datos..."
echo "INFORME PROYECTOR $DEV" >"$OUT"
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
echo "LISTO. Envia a Claude el archivo $OUT"
