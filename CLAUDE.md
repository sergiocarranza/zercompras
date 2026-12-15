# ZerShopping: instrucciones para Claude

ZerShopping existe en **dos lenguajes** y tiene que hacer lo mismo en todos lados. En cada cambio de funciones o
de datos, hacerlo en **todas** las partes (o anotar en el LEEME qué queda pendiente y por qué):

1. **Núcleo Dart** (`nucleo/lib/`): modelos, base SQLite (`repositorio_sqlite.dart`), interfaz `Almacen`
   (`almacen.dart`), API (`api.dart`) y cliente HTTP (`remoto.dart`, para sincronizar con la Mac).
2. **Servidor HTTP** (`nucleo/lib/servidor_http.dart`): la app de la Mac lo abre (puerto 3003) para que el iPhone y el
   iPad sincronicen con ella. `servidor/` es el mismo como programa aparte (pruebas). **No se usa Google Cloud.**
3. **App Flutter** (`lib/`): iPhone, Android, Mac y web.
4. **App iOS nativa** (`~/ClaudeRoot/zercompras/ZerCompras-iOS`, SwiftUI): núcleo reescrito en Swift en
   `ZerCompras/Nucleo/` (BaseLocal = repositorio_sqlite, Remoto = remoto, Despachador = api) y pantallas en
   `ZerCompras/Vistas/` (una por cada pantalla de Flutter). Actualizar también su LEEME.md. El proyecto Xcode usa
   carpeta sincronizada: los archivos nuevos dentro de `ZerCompras/` entran solos.

**Sincronización** (botón ↻): solo suma lo que falta de cada lado (`exportar`/`importar`/`sincronizar` en
`repositorio_sqlite.dart` y `BaseLocal.swift`). Toda tabla nueva necesita `uid` y `origen`, entrar en
`tablasSincronizadas`, en `exportar` e `importar` (Dart y Swift) y casos en el contrato. Todo dato nuevo que se crea
guarda `origen` (el equipo) y las pantallas lo muestran con `IconoOrigen`.
Excepción (v1.29.0): el archivado de las compras cerradas (`archivada` + `archivada_cambio`, UTC con milisegundos)
viaja en los dos sentidos y gana el cambio más reciente.

**Contrato** (`contrato/`, ver su LEEME): la API (POST `/api/<método>`, mismos nombres de método y de argumentos,
mismo JSON de salida) es la referencia común.
- Método nuevo o cambiado: tocar `api.dart`, `remoto.dart`, `repositorio_sqlite.dart`, `almacen.dart` y en Swift
  `Almacen.swift`, `BaseLocal.swift`, `Remoto.swift`, `Despachador.swift`; agregar o ajustar sus pasos en
  `contrato/casos.json` (regla, mensaje de error y resultado esperado).
- Formato nuevo (fechas, montos, orden): `formato.dart` y `Formato.swift`, con su caso en `"formatos"`.
- Esquema de la base: subir la versión de esquema en los dos (`versionEsquema`) con su migración (`_migrarA2`, …),
  probando que una base vieja se actualiza.
- Los mensajes para el usuario son los mismos en Dart y Swift (el contrato compara textos de error).

**Versión** (MAYOR.MENOR.PARCHE, común a todo): se cambia solo en `contrato/version.json` y se copia con
`node ~/ClaudeRoot/zercompras/contrato/sincronizar.mjs` (núcleo, pubspec, servidor, Version.swift y proyecto Xcode).
PARCHE para correcciones, MENOR para funciones nuevas, MAYOR para cambios incompatibles.

**Íconos:** todos van de color según su función: `ColoresIcono` (`lib/pantallas/colores_iconos.dart`) y `ColorIcono`
(`Comunes.swift`), con los mismos colores. Ningún ícono nuevo queda gris o sin color.

**Bitácora** (`BITACORA.md`, en la raíz): en cada versión nueva agregar arriba su sección «## X.Y.Z — fecha» con lo que
cambió, en palabras del usuario. La app de Mac la muestra (ícono del libro junto al título); no aparece en iPhone, iPad, Android ni web.
Después de guardar la versión: `git add -A && git commit -m "vX.Y.Z: …" && git tag -a vX.Y.Z -m "Versión X.Y.Z"`.

**Publicar (`//commit`):** los commits y etiquetas quedan solo en la Mac para probarlos. NO se sube nada a GitHub
(sergiocarranza/zercompras, privado) hasta que Sergio escriba «//commit». Entonces: confirmar que todo esté guardado
(commit y etiqueta), crear el aviso `touch ~/ClaudeRoot/zercompras/.git/publicar` y esperar: el agente
`local.zercompras.publicar` de la Mac (`contrato/instalar-publicacion.sh`) sube `main` y las etiquetas y borra el aviso.
Para comprobar: `git status -sb` sin «ahead» y que el aviso ya no exista. Registro: `~/Library/Logs/ZerCompras-publicar.log`.

**Ícono** (carrito de compras): `assets/icono/dibujar.py` genera `icono.png` (y el primer plano de Android).
`python3 assets/icono/aplicar.py` lo pone en todas las plataformas de Flutter (iOS, Android, Mac, web) y en la app
iOS nativa (AppIcon y el logo `Logo` que se ve dentro de la app); `preparar.sh` además corre `flutter_launcher_icons`.
`sincronizar.mjs --verificar` avisa si el ícono de la app iOS quedó distinto. Dentro de las apps el logo es `LogoZer`
(`lib/pantallas/logo.dart` y `Comunes.swift`): pantalla de arranque y «Sincronizar».

**Comprobar** antes de dar algo por terminado: `node contrato/sincronizar.mjs --verificar` (se puede correr en la
nube) y pedirle a Sergio que corra en la Mac `zsh ~/ClaudeRoot/zercompras/contrato/probar.sh` (Dart y Swift con
los mismos casos) y compile la app iOS en Xcode. Esta sesión no tiene Flutter, Dart ni Swift.

Siempre: LEEME.md al día (español), no tocar `servidor/datos/` ni bases reales al probar.
