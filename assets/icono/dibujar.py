# Uso: cd ~/ClaudeRoot/zercompras/assets/icono && python3 dibujar.py  (necesita Pillow). Después: node ../../contrato/sincronizar.mjs
# Ícono de ZerShopping: carrito de compras blanco sobre degradé verde (1024x1024, sin transparencia).
from PIL import Image, ImageDraw, ImageFilter

S = 4096  # se dibuja grande y se reduce (bordes suaves)
k = S / 1024

def p(x, y): return (x * k, y * k)

# Fondo: degradé vertical verde (color de la app #2E7D32)
fondo = Image.new("RGB", (S, S))
arriba, abajo = (76, 175, 80), (27, 94, 32)
d = ImageDraw.Draw(fondo)
for y in range(S):
    t = y / (S - 1)
    c = tuple(round(arriba[i] + (abajo[i] - arriba[i]) * t) for i in range(3))
    d.line([(0, y), (S, y)], fill=c)

capa = Image.new("RGBA", (S, S), (0, 0, 0, 0))
dc = ImageDraw.Draw(capa)
blanco = (255, 255, 255, 255)
w = 46 * k  # grosor de línea

# Manija: desde arriba a la izquierda hasta el canasto
dc.line([p(150, 260), p(255, 260), p(345, 640)], fill=blanco, width=int(w), joint="curve")
for c in [p(150, 260)]:
    r = w / 2
    dc.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=blanco)

# Canasto (trapecio) con contorno grueso
canasto = [p(285, 360), p(860, 360), p(790, 640), p(345, 640)]
dc.polygon(canasto, fill=(255, 255, 255, 60))
dc.line(canasto + [canasto[0]], fill=blanco, width=int(w), joint="curve")
# Rejilla del canasto
for x0, x1 in [(450, 480), (575, 575), (700, 670)]:
    dc.line([p(x0, 360), p(x1, 640)], fill=blanco, width=int(w * 0.55))
dc.line([p(310, 500), p(830, 500)], fill=blanco, width=int(w * 0.55))

# Base: de la esquina del canasto hacia atrás
dc.line([p(345, 640), p(320, 730), p(800, 730)], fill=blanco, width=int(w), joint="curve")
r = w / 2
for c in [p(800, 730)]:
    dc.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=blanco)

# Ruedas
for cx in (380, 740):
    R = 62 * k
    c = p(cx, 815)
    dc.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], fill=blanco)
    R2 = 24 * k
    dc.ellipse([c[0] - R2, c[1] - R2, c[0] + R2, c[1] + R2], fill=(27, 94, 32, 255))

# Sombra suave debajo del carrito
sombra = Image.new("RGBA", (S, S), (0, 0, 0, 0))
sombra.paste((0, 0, 0, 90), mask=capa.split()[3])
sombra = sombra.filter(ImageFilter.GaussianBlur(18 * k))
fondo = fondo.convert("RGBA")
fondo.alpha_composite(sombra, (int(10 * k), int(16 * k)))
fondo.alpha_composite(capa)

ico = fondo.convert("RGB").resize((1024, 1024), Image.LANCZOS)
ico.save("icono.png")

# Primer plano para el ícono adaptable de Android (carrito sobre transparente, con margen de seguridad)
fg = capa.resize((1024, 1024), Image.LANCZOS)
lienzo = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
chico = fg.resize((680, 680), Image.LANCZOS)
lienzo.alpha_composite(chico, (172, 172))
lienzo.save("icono_primer_plano.png")
