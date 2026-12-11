# Aplica el ícono (icono.png) a todas las plataformas de la app Flutter y a la app iOS nativa,
# respetando los nombres y tamaños de los archivos que ya existen. No necesita Flutter: solo Pillow.
#   cd ~/ClaudeRoot/zercompras/assets/icono && python3 aplicar.py
# (Es lo mismo que hace «dart run flutter_launcher_icons» en preparar.sh, más los colores de la web.)
import json
import re
import shutil
from pathlib import Path

from PIL import Image, ImageDraw

AQUI = Path(__file__).resolve().parent
ZC = AQUI.parent.parent
IOS_NATIVA = ZC / "ZerCompras-iOS"
VERDE = "#2E7D32"

icono = Image.open(AQUI / "icono.png").convert("RGB")
cambios = []


def guardar(img, destino: Path):
    destino.parent.mkdir(parents=True, exist_ok=True)
    img.save(destino, optimize=True)
    cambios.append(str(destino.relative_to(ZC.parent)))


def cuadrado(lado):
    return icono.resize((lado, lado), Image.LANCZOS)


def estilo_mac(lado):
    """Cuadrado redondeado con margen, como los íconos de macOS."""
    lienzo = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    interior = 824
    mascara = Image.new("L", (interior, interior), 0)
    ImageDraw.Draw(mascara).rounded_rectangle([0, 0, interior - 1, interior - 1], radius=185, fill=255)
    lienzo.paste(icono.resize((interior, interior), Image.LANCZOS), (100, 100), mascara)
    return lienzo.resize((lado, lado), Image.LANCZOS)


# iPhone/iPad (Flutter): todos los PNG del AppIcon con su tamaño actual
for f in sorted((ZC / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png")):
    guardar(cuadrado(Image.open(f).size[0]), f)

# Mac (Flutter)
for f in sorted((ZC / "macos/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png")):
    guardar(estilo_mac(Image.open(f).size[0]), f)

# Android: ic_launcher de cada densidad
for f in sorted((ZC / "android/app/src/main/res").glob("mipmap-*/ic_launcher.png")):
    guardar(cuadrado(Image.open(f).size[0]), f)

# Web: favicon e íconos del manifiesto
web = ZC / "web"
for f in [web / "favicon.png", *sorted((web / "icons").glob("*.png"))]:
    if f.exists():
        guardar(cuadrado(Image.open(f).size[0]), f)
manifiesto = web / "manifest.json"
if manifiesto.exists():
    m = json.loads(manifiesto.read_text())
    m.update(name="ZerShopping", short_name="ZerShopping", background_color=VERDE, theme_color=VERDE,
             description="Planear y registrar las compras del supermercado.")
    manifiesto.write_text(json.dumps(m, indent=4, ensure_ascii=False) + "\n")
    cambios.append(str(manifiesto.relative_to(ZC.parent)))
indice = web / "index.html"
if indice.exists():
    s = indice.read_text()
    t = re.sub(r"<title>.*?</title>", "<title>ZerShopping</title>", s)
    t = re.sub(r'(name="apple-mobile-web-app-title" content=")[^"]*"', r'\1ZerShopping"', t)
    t = re.sub(r'(name="description" content=")[^"]*"', r'\1Planear y registrar las compras del supermercado."', t)
    if t != s:
        indice.write_text(t)
        cambios.append(str(indice.relative_to(ZC.parent)))

# App iOS nativa (SwiftUI): ícono de la app y logo para mostrar dentro de la app
if IOS_NATIVA.exists():
    activos = IOS_NATIVA / "ZerCompras/Assets.xcassets"
    # Copia exacta (sincronizar.mjs --verificar compara los bytes con assets/icono/icono.png)
    shutil.copyfile(AQUI / "icono.png", activos / "AppIcon.appiconset/icono.png")
    cambios.append(str((activos / "AppIcon.appiconset/icono.png").relative_to(ZC.parent)))
    guardar(cuadrado(512), activos / "Logo.imageset/logo.png")
    contenido = activos / "Logo.imageset/Contents.json"
    contenido.write_text(json.dumps({
        "images": [{"filename": "logo.png", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")

print(f"Ícono aplicado a {len(cambios)} archivos:")
for c in cambios:
    print("  " + c)
