#!/bin/zsh
# Instala (una sola vez) el agente de macOS que sube ZerShopping a GitHub (rama main y etiquetas) cuando se pide con
# «//commit» (aviso .git/publicar en ~/ClaudeRoot/zercompras).
#
# Uso (en la Terminal del Mac):   zsh ~/ClaudeRoot/zercompras/contrato/instalar-publicacion.sh
# Para quitarlo:                  zsh ~/ClaudeRoot/zercompras/contrato/instalar-publicacion.sh --quitar
# Registro:                       ~/Library/Logs/ZerCompras-publicar.log
set -euo pipefail
AQUI="${0:A:h}"
RAIZ="${AQUI:h}"
ETIQUETA="local.zercompras.publicar"
PLIST="$HOME/Library/LaunchAgents/$ETIQUETA.plist"
DOMINIO="gui/$(id -u)"
export PATH=/opt/homebrew/bin:/usr/local/bin:$PATH

launchctl bootout "$DOMINIO/$ETIQUETA" 2>/dev/null || true
if [[ "${1:-}" == "--quitar" ]]; then
  rm -f "$PLIST"; echo "Publicación de ZerShopping quitada."; exit 0
fi
command -v gh >/dev/null || { echo "Falta GitHub CLI: brew install gh && gh auth login"; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Primero iniciá sesión: gh auth login"; exit 1; }
gh auth setup-git                     # git usa la sesión de gh para subir (sin pedir contraseña)
chmod +x "$AQUI/publicar-github.sh"

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$ETIQUETA</string>
  <key>ProgramArguments</key><array>
    <string>/bin/zsh</string><string>$AQUI/publicar-github.sh</string>
  </array>
  <key>WatchPaths</key><array>
    <string>$RAIZ/.git/publicar</string>
  </array>
  <key>StartInterval</key><integer>600</integer>
  <key>ThrottleInterval</key><integer>30</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/ZerCompras-publicar.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/ZerCompras-publicar.log</string>
</dict></plist>
PLIST
launchctl bootstrap "$DOMINIO" "$PLIST"
echo "Listo: los cambios de ZerShopping quedan en la Mac; con «//commit» se suben a GitHub."
echo "Registro: ~/Library/Logs/ZerCompras-publicar.log"
