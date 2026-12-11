#!/bin/zsh
# Publica ZerShopping: sube a GitHub (remoto origin, sergiocarranza/zercompras) la rama main y las etiquetas vX.Y.Z.
# Los cambios se guardan en git en la Mac y se prueban ahí; recién se publican cuando Sergio escribe «//commit»:
# Claude crea el aviso .git/publicar y el agente de macOS local.zercompras.publicar (ver instalar-publicacion.sh)
# corre este script, sube todo y borra el aviso.
# A mano:  zsh ~/ClaudeRoot/zercompras/contrato/publicar-github.sh --ahora
export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin
cd "${0:A:h:h}" || exit 1
# Sin el aviso de «//commit» (o --ahora) no se publica nada
[[ -e .git/publicar || "$1" == "--ahora" ]] || exit 0
sleep 15                                   # deja terminar el commit y la etiqueta
for i in {1..20}; do [[ -e .git/index.lock ]] || break; sleep 3; done
rm -f .git/stale-*                         # restos de candados que deja git al guardar desde Claude
git remote get-url origin >/dev/null 2>&1 || { echo "Sin remoto origin"; exit 1; }
salida=$( { git push origin main && git push origin --tags; } 2>&1 )
if [[ $? -ne 0 ]]; then
  echo "=== $(date '+%F %T') ERROR al subir a GitHub (¿sesión de gh vencida? correr: gh auth login)"; echo "$salida"
  exit 1
fi
echo "=== $(date '+%F %T') Subido: $(git rev-parse --short HEAD) $(git describe --tags --abbrev=0 2>/dev/null)"
rm -f .git/publicar
