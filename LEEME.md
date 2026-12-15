# ZerShopping

App Flutter para planear y registrar las compras del supermercado, con base **SQLite** en cada equipo (iPhone, iPad,
Android y Mac). No usa Google Cloud ni ningún servidor externo.

**Sincronizar:** la Mac (con ZerShopping abierta) es el punto de encuentro. En el iPhone o el iPad, el botón ↻ de arriba
(o Maestros → ⚙︎ Sincronizar) le manda a la Mac lo que ella no tiene y se trae lo que le falta. **Solo se suma:** no se
pisa ni se borra nada; lo único que se completa son la tienda y la descripción de un producto del plan cuando en un
equipo están vacías y en el otro no. Cada dato muestra con un ícono de color en qué equipo se ingresó: 🖥 computadora (azul) = Mac,
📱 celular (verde) = iPhone, tablet (naranja) = iPad.

**Ícono:** un carrito de compras blanco sobre verde, igual en todas las plataformas y en la app iOS nativa
(`assets/icono/`: `dibujar.py` lo dibuja y `aplicar.py` lo pone en iPhone, Android, Mac, web y la app iOS nativa).
También se ve dentro de la app, al abrirla y en Maestros → ⚙︎ Sincronizar.

Hay también una **app nativa de iPhone/iPad en SwiftUI**, paralela a esta: `~/ClaudeRoot/zercompras/ZerCompras-iOS` (ver su
LEEME). Las dos usan la misma API y los mismos datos, y se mantienen iguales con el **contrato** (`contrato/`):
una sola versión (`contrato/version.json`) y los mismos casos de prueba (`contrato/casos.json`) corridos en Dart y en
Swift. Todo junto: `zsh ~/ClaudeRoot/zercompras/contrato/probar.sh`. Reglas para cada cambio: `CLAUDE.md`.

## Primera vez

1. `zsh ~/ClaudeRoot/zercompras/preparar.sh` — crea `ios/`, `android/`, `macos/` y `web/`, baja los paquetes, agrega
   los permisos de red (la Mac recibe sincronizaciones; el iPhone busca la Mac en la red local) y corre el análisis y
   las pruebas (app, núcleo y servidor).
2. `cd ~/ClaudeRoot/zercompras && flutter run` y elegí el dispositivo.

## Sincronizar entre la Mac, el iPhone y el iPad

1. Abrí ZerShopping en la Mac y entrá a **Maestros → ⚙︎**: muestra la dirección de la Mac (por ejemplo
   `sergios-macbook-air.local`). La app de la Mac escucha en el puerto **3003** mientras está abierta (la primera vez
   macOS puede preguntar si permite conexiones entrantes: Permitir).
2. En el iPhone o iPad: **Maestros → ⚙︎ → Dirección de la Mac** → esa dirección → **Sincronizar ahora**. Después alcanza
   con el botón ↻ de arriba en cualquier pestaña. Fuera de casa: con Tailscale encendido en los dos, el nombre de la Mac en
   Tailscale (`mi-mac.tu-red.ts.net`). iOS pide permiso para usar la red local: Permitir.
3. **Solos:** el iPhone/iPad (y Android) sincronizan sin tocar nada al abrir ZerShopping y cada 30 segundos mientras
   está abierta; cada 5 segundos preguntan a la Mac si hay aviso (`GET /api/aviso`, liviano). En la Mac, **Maestros → ⚙︎
   → Enviar a los equipos** cambia ese aviso y los equipos abiertos sincronizan en unos segundos (también cuando otro
   equipo le sumó datos a la Mac). Si llega algo nuevo aparece «Llegaron N datos nuevos de la Mac»; si no, las pantallas
   no se recargan. Con la app cerrada no se puede: iOS no deja recibir conexiones y el push de Apple pide la cuenta paga.

**Qué se suma y qué no:**
- Se suma todo lo que falte del otro lado: categorías, tiendas, monedas, productos, planes (con sus productos) y compras
  **cerradas** (con su detalle). La compra abierta viaja cuando se cierra.
- Las categorías, tiendas, productos y monedas se reconocen por su nombre (código en las monedas): «Papas» creada en el
  iPhone y en la Mac es la misma. Lo demás se reconoce por un identificador propio de cada dato.
- No se copian cambios ni borrados: si se edita un precio o se elimina algo en un equipo, el otro queda como estaba (y lo
  eliminado puede volver en la próxima sincronización). Excepciones: un plan que ya se compró en otro equipo queda
  «ejecutado» también acá, y una compra cerrada que se archivó o desarchivó viaja con ese estado (si cambió en los dos
  equipos, gana el cambio más reciente; v1.29.0).
- La moneda predeterminada de cada equipo no cambia. Cada compra conserva su número («Compra # 0003») y su ícono de
  equipo, así que dos compras de equipos distintos pueden tener el mismo número.

**Datos:** cada equipo tiene su base (`zercompras.db`); en la Mac, en el contenedor de la app. La base pasa sola a la
versión 3 del esquema (identificador y origen de cada dato, número de compra).

## Pantallas (barra inferior)

| Opción | Qué hace |
|---|---|
| **Planear** | Lista de planes de compra activos (puede haber varios a la vez). En cada plan: «Agregar producto» abre una ventana que pide **categoría → producto → cantidad → tienda** (y descripción opcional); el ícono de lista de arriba abre el maestro agrupado por categoría (plegadas: un toque o clic las abre; al buscar se abren solas), con búsqueda y alta rápida de productos: al marcar cada producto se abre la misma ventana para su tienda, cantidad y descripción. Los productos del plan van agrupados por tienda, plegadas (un toque o clic las abre; «Sin tienda» al final). Cada renglón tiene 🗑️ para quitarlo (con «Deshacer»), el nombre, una descripción opcional (marca, tamaño…; se pide al agregar un solo producto y se edita tocándola), la cantidad (− / + o tocar para escribirla) y un botón ⇄ para pasarlo a otra tienda (el nombre de la tienda está en el encabezado del grupo). La descripción pasa a la compra y a los pendientes. El ícono de tienda arriba asigna la misma tienda a todos. |
| **Comprar** | Se elige uno de los planes activos (o «Comprar sin plan»); con la compra ya empezada, tocar «Plan: …» en el encabezado permite pasar a otro plan activo (si hay productos marcados o con precio, pide confirmación porque se descartan; el plan anterior queda como estaba) y se registra la fecha de hoy (tocar el encabezado para cambiarla) y la moneda predeterminada (el chip de moneda permite cambiarla). Los productos van agrupados por tienda (plegadas: un toque las abre; cada una muestra cuántos van comprados). Lo que se agrega o cambia en el plan mientras se compra entra en la compra abierta. Cada producto tiene un checkbox a la izquierda y otro a la derecha que se marcan y desmarcan juntos, un botón ⇄ para pasarlo a otra tienda y los campos **Cantidad** y **Precio** (se graban al salir del campo o con Enter). Se pueden agregar productos no planeados (🛒+) y quitar productos deslizando a la izquierda. Abajo: cuántos van comprados y el total. |
| **Cerrar compra** | Graba todo. Si quedaron productos sin marcar pregunta si se agregan a un **Plan de Compra Nuevo** («Pendientes de Compra # xxxx»). El plan usado pasa a «ejecutado». Muestra el encabezado: **Compra # xxxx, Cerrada: dd/mm/aaaa, total gastado**. |
| **Historial** | Encabezados de las compras cerradas y su detalle (comprados / no comprados, precio de cada uno). |
| **Barras** | Arriba, en cada pestaña: el carrito y «ZerShopping - v<versión>» (en la Mac también en el título de la ventana). Abajo, la barra de pestañas siempre visible, también dentro del detalle de un plan, de una compra o de la lista de productos (volver a tocar la pestaña regresa a su pantalla principal). |
| **Ventana (Mac)** | Abre de 600 × 750 (ancho × alto), centrada; `macos/Runner/MainFlutterWindow.swift`. |
| **Archivar compras** | En Historial, cada compra cerrada se puede archivar (preguntando antes): deja de verse; el ícono de archivo de arriba las muestra y permite desarchivarlas. No se borra nada. Se sincroniza: si una compra se archiva o desarchiva en dos equipos, gana el cambio más reciente. |
| **Acerca de** | Tocar el nombre «ZerShopping - v…» arriba a la izquierda abre una ventana con título, autor, versión y lenguaje; tocarla la cierra. |
| **Bitácora** | Solo en la Mac: el ícono del libro junto al nombre abre la bitácora de cambios (`BITACORA.md`). |
| **Agregar** | Siempre con el ícono **＋** (sin botones de texto). Cada grupo plegable (categoría o tienda) tiene además su propio ＋, que agrega en ese grupo sin abrirlo ni cerrarlo: producto en esa categoría (Maestros y lista de productos), producto del plan en esa tienda, producto no planeado en esa tienda. También: nuevo plan, producto del plan, producto no planeado, nuevo producto, categoría, unidad y cada pestaña de Maestros. |
| **Maestros compactos** | Filas de poca altura. En Productos, cada categoría es un enlace azul subrayado (abre/cierra) con la cantidad a su lado y el ＋ a la derecha. En Categorías, Tiendas y Unidades la cantidad (productos; en Tiendas, productos de los planes abiertos que faltan comprar ahí; productos que la usan) va al medio de la fila; cada categoría tiene su ＋ para un producto nuevo en ella. |
| **Grupos plegables** | En Maestros › Productos las categorías empiezan plegadas: un clic abre una (y cierra la que estaba abierta), otro clic la cierra. En la fila de las pestañas de Maestros: el **ojo** a la izquierda y «＋» a la derecha (agrega en la pestaña que se ve). El ojo: abierto cuando hay grupos replegados (lo despliega todo), cerrado cuando todo está desplegado (lo repliega todo). En Categorías, Tiendas, Unidades y Monedas el ojo muestra u oculta el detalle de cada fila (productos que tiene o usa, abreviatura, código y símbolo, equipo donde se ingresó). El mismo ojo está arriba en el plan, en la compra y en la lista de productos. En el plan las tiendas empiezan replegadas y van como acordeón: abrir una repliega las demás. |
| **Cada producto en Comprar** | A la izquierda **Cancelar** (X roja: no se compra; deshace lo confirmado, apagada si no hay nada que deshacer) y a la derecha **Salvar** (ícono azul de guardar: confirma que se compró; queda resaltado). A la derecha del precio, una casilla **resuelto / pendiente** (el mismo estado). Filas compactas. Abajo, el total y «Cerrar compra». |
| **Diálogos** | Guardar lleva un ícono azul de guardar y Cancelar una «X» gruesa roja, en todas las pantallas. |
| **Maestros** | Productos (agrupados por categoría), **Categorías**, Tiendas, **Unidades** (nombre y abreviatura: Kilo = Kg, Gramos = g, Unidad = und, Paquete = Paq, Bolsa = Bag; el producto elige su unidad de la lista) y **Monedas** (código, nombre, símbolo; ⭐ la predeterminada): alta, edición y baja. Todo en orden alfabético, sin distinguir mayúsculas ni acentos. En **Nuevo producto** la categoría va primero. Todos los desplegables (categoría, tienda, moneda) se manejan con el teclado: la primera letra salta a la primera opción que empieza con ella y repetirla avanza a la siguiente; con el campo enfocado (Tab), la letra abre el desplegable ahí. |

## Reglas

- **Total gastado** = suma de los precios de los productos marcados como comprados. El precio es el importe
  pagado por ese renglón (no se multiplica por la cantidad).
- Solo puede haber **una compra abierta** a la vez; queda guardada aunque se cierre la app.
- Un tipo con productos no se puede eliminar. Un producto que figura en compras cerradas se oculta en vez de
  borrarse (el historial lo conserva); si se vuelve a crear con el mismo nombre, se reactiva.
- Al eliminar una tienda, los planes y compras que la usaban quedan «Sin tienda».
- Monedas iniciales: Sol (PEN, S/, predeterminada), Dólar estadounidense (USD, US$) y Peso argentino (ARS, $). No se puede eliminar la predeterminada ni una moneda con compras registradas. El Historial suma el total general por moneda.
- La base pasa sola de una versión a otra: la 2 agrega monedas (las compras anteriores quedan en soles) y la 3 lo
  necesario para sincronizar (los datos anteriores quedan sin ícono de equipo).

## Código

```
nucleo/                         paquete Dart puro, compartido por la app y el servidor
  lib/almacen.dart              interfaz Almacen (todo lo que la app pide), ErrorZer, versionZer
  lib/repositorio_sqlite.dart   esquema SQLite, datos iniciales, migraciones y consultas
  lib/api.dart                  API del servidor: POST /api/<método> con JSON → Almacen
  lib/remoto.dart               cliente de esa API (RepositorioRemoto implementa Almacen)
  lib/modelos.dart, formato.dart
  test/                         pruebas de la base (dart test)
  lib/servidor_http.dart        servidor HTTP (dart:io): lo abre la app de la Mac para recibir sincronizaciones
servidor/                       el mismo servidor como programa aparte (pruebas: el contrato por HTTP)
  bin/servidor.dart             --puerto 3003 --datos <carpeta> --web <build/web>
  test/                         el flujo completo por HTTP (dart test)
contrato/                       version.json, casos.json (Dart ↔ Swift), sincronizar.mjs, probar.sh
  ../nucleo/lib/contrato.dart   corredor de casos.json en Dart (gemelo: ZerCompras-iOS/Contrato/)
lib/
  datos/conexion.dart           base de este equipo, origen (mac/iphone/ipad) y sincronizar con la Mac
  datos/local_io.dart           base SQLite y, en la Mac, el punto de encuentro (puerto 3003)
  pantallas/servidor.dart       Maestros → ⚙︎ Sincronizar
  main.dart                     barra inferior y tema
  pantallas/planear.dart        planes y detalle del plan
  pantallas/comprar.dart        compra abierta y cierre
  pantallas/historial.dart      compras cerradas
  pantallas/maestros.dart       productos, tipos y tiendas
  pantallas/selector_productos.dart
  pantallas/comunes.dart        diálogos y controles compartidos
```

### Tablas

`tipos`, `tiendas`, `unidades(nombre, abreviatura)`, `productos(tipo_id, unidad = abreviatura, activo)`, `planes(estado: activo|ejecutado)`,
`plan_items(plan_id, producto_id, cantidad, tienda_id, descripcion)`, `monedas(codigo, nombre, simbolo, predeterminada)`, `compras(numero, plan_id, moneda_id, fecha, estado: abierta|cerrada, cerrada, total)`,
`compra_items(compra_id, producto_id, cantidad, tienda_id, descripcion, precio, comprado, planeado)`.

Todas las tablas tienen además `uid` (identificador para sincronizar; en los maestros sale del nombre, por ejemplo
`producto:papas`) y `origen` (equipo donde se ingresó: `mac`, `iphone`, `ipad`, `android`…).
