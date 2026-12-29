#!/bin/bash
# Músicos MX — instala la app desde un .dmg y comprueba que abre y no se cierra (GPL-3.0-o-posterior)
# Uso: bash scripts/probar-mac.sh archivo.dmg [carpeta-de-capturas]
set -euo pipefail
DMG="$1"; OUT="${2:-/tmp/prueba-mac}"; PORT=9333
mkdir -p "$OUT"
MNT=$(mktemp -d)
hdiutil attach "$DMG" -mountpoint "$MNT" -nobrowse -quiet
SRC=$(find "$MNT" -maxdepth 1 -name '*.app' | head -1)
DEST="/Applications/$(basename "$SRC")"
rm -rf "$DEST"; ditto "$SRC" "$DEST"
hdiutil detach "$MNT" -quiet || true

# Electron compara byte a byte la ruta real de sus procesos auxiliares con el nombre de
# Info.plist: un acento se guarda distinto en cada sitio y la app se cierra al arrancar.
if find "$DEST/Contents/MacOS" "$DEST/Contents/Frameworks" | LC_ALL=C grep -q '[^ -~]'; then
  echo "AVISO: hay nombres con acentos dentro de $DEST"
fi
codesign --verify --deep --strict "$DEST"
touch "$OUT/inicio"
open -n "$DEST" --args --remote-debugging-port=$PORT
OK=0
for _ in $(seq 1 30); do
  sleep 2
  if curl -s "http://127.0.0.1:$PORT/json" | tee "$OUT/paginas.json" | grep -q 'index.html'; then OK=1; break; fi
done
sleep 10
screencapture -x "$OUT/$(basename "$DMG" .dmg).png" || true
VIVOS=$(pgrep -f "$DEST/Contents" | wc -l | tr -d ' ')
find ~/Library/Logs/DiagnosticReports -name '*sicos MX*' -newer "$OUT/inicio" -exec cp {} "$OUT/" \; 2>/dev/null || true
echo "Página cargada: $OK · procesos vivos: $VIVOS"
cat "$OUT/paginas.json" || true
pkill -f "$DEST/Contents" || true
sleep 2
if [ "$OK" != 1 ] || [ "$VIVOS" -lt 3 ]; then echo "ERROR: la app no se mantiene abierta"; ls "$OUT"; exit 1; fi
echo "CORRECTO: la app abre y sigue abierta"
