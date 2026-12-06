#!/bin/zsh
# Prueba que Flutter/Dart (núcleo y servidor) y la app iOS (Swift) se comporten igual.
# Uso (en la Terminal del Mac):  zsh ~/ClaudeRoot/zercompras/contrato/probar.sh
#  1. versiones y lista de métodos iguales en todos lados (sincronizar.mjs --verificar)
#  2. Dart: núcleo (base local) y servidor (cliente HTTP → servidor), con contrato/casos.json
#  3. Swift: el núcleo de ZerCompras-iOS con los mismos casos, en su base local y contra el servidor Dart
set -euo pipefail
ZC="${0:A:h:h}"
IOS="$ZC/ZerCompras-iOS"
CASOS="$ZC/contrato/casos.json"

echo "== 1. Versiones y API"
node "$ZC/contrato/sincronizar.mjs" --verificar

echo "\n== 2. Dart"
(cd "$ZC/nucleo" && dart pub get >/dev/null && dart test)
(cd "$ZC/servidor" && dart pub get >/dev/null && dart test)

echo "\n== 3. Swift"
if ! command -v swiftc >/dev/null; then echo "Falta swiftc (instalá Xcode)"; exit 1; fi
mkdir -p "$ZC/contrato/build"
BIN="$ZC/contrato/build/contrato-swift"
swiftc -O -o "$BIN" "$IOS"/ZerCompras/Nucleo/*.swift "$IOS"/Contrato/*.swift
"$BIN" "$CASOS"

PUERTO=3999
DATOS=$(mktemp -d)
(cd "$ZC/servidor" && dart run bin/servidor.dart --puerto $PUERTO --datos "$DATOS" >/dev/null 2>&1) &
SRV=$!
trap 'kill $SRV 2>/dev/null; pkill -f "servidor.dart --puerto $PUERTO" 2>/dev/null; rm -rf "$DATOS"' EXIT
for i in {1..60}; do curl -sf http://127.0.0.1:$PUERTO/api/version >/dev/null && break; sleep 0.5; done
"$BIN" "$CASOS" --servidor http://127.0.0.1:$PUERTO/

echo "\nTodo igual en Dart y Swift."
