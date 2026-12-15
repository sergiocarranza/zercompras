# Bitácora de cambios de ZerShopping (antes ZerCompras)

Lo más nuevo arriba. Cada versión vale para todas las apps (Flutter y SwiftUI), salvo que se indique.

## 1.30.0 — 15 de diciembre de 2026
- Planear e Historial: al desplegar un plan o una compra se ven solo sus tiendas (con cantidad y subtotal); los productos de cada tienda aparecen recién al tocar la tienda, y otro toque los repliega.

## 1.29.0 — 14 de diciembre de 2026
- El estado «archivada» de las compras cerradas se sincroniza entre la Mac, el iPhone y el iPad. Si una compra se archivó en un equipo y se desarchivó en otro, gana el cambio más reciente.
- Base de datos versión 7 (columna `archivada_cambio`: cuándo se archivó o desarchivó, en UTC). Las compras archivadas antes de esta versión no tienen fecha de cambio: se toman como más viejas que cualquier cambio nuevo.
- Al sincronizar, si cambió el archivado de alguna compra, la pantalla se recarga como cuando llegan datos nuevos.

## 1.28.0 — 14 de diciembre de 2026
- Íconos de las pestañas de abajo con color propio: Planear azul, Comprar verde, Historial blanco (con un contorno gris fino para que se vea sobre la barra clara) y Maestros naranja. Ahora también en la app nativa de iPhone/iPad.

## 1.27.0 — 14 de diciembre de 2026
- La app se llama ZerShopping en todos lados: en la Mac, el archivo es ZerShopping.app y el menú dice «Acerca de / Ocultar / Salir de ZerShopping»; en la app Flutter de iPhone, también su nombre interno. Identificadores y datos no cambian.
- Historial: sin flecha a la derecha (queda solo el ícono de archivar). Tocar una compra despliega ahí mismo sus productos agrupados por tienda, numerados, con precio y subtotal de cada tienda (y los no comprados aparte); otro toque la repliega.
- Planear: igual, tocar un plan despliega sus productos por tienda, numerados, con su cantidad; «Editar plan» (debajo, en el menú ⋮ o deslizando en iPhone/iPad) lo abre para cambiarlo.

## 1.26.0 — 14 de diciembre de 2026
- Archivar: ícono nuevo (tres carpetas archivadoras) como botón directo en cada compra del Historial, en lugar del menú «⋮»; sigue preguntando antes. En una compra archivada, el mismo botón la desarchiva. El botón «Ver archivadas» de arriba también lleva este ícono, con la cantidad, y en iPhone queda visible en la barra (ya no dentro del menú «···»).

## 1.25.0 — 14 de diciembre de 2026
- Historial, detalle de una compra cerrada: lo comprado va agrupado por tienda. Cada tienda muestra siempre su cantidad de productos y su subtotal, empieza replegada y se despliega al tocarla (reemplaza la lista «Subtotal por tienda» de 1.23.0).
- Plan y Comprar: los productos van numerados consecutivamente (1, 2, 3…) en el orden en que se ven, por tienda; la numeración sigue de una tienda a la siguiente. También en el detalle de una compra cerrada.

## 1.24.0 — 14 de diciembre de 2026
- Historial: las compras cerradas se pueden **archivar** (menú ⋮ de cada compra en Flutter; deslizar a la izquierda o mantener apretado en iPhone/iPad), siempre preguntando antes. La compra archivada deja de verse en el Historial y en su total; no se borra nada.
- Ícono de archivo arriba («Ver archivadas», con la cantidad): muestra también las archivadas, marcadas «Archivada», con la opción **Desarchivar**.
- Base de datos versión 6 (columna `archivada` en compras) y método nuevo de la API `archivarCompra`. Archivar es de cada equipo: no viaja en la sincronización.

## 1.23.0 — 14 de diciembre de 2026
- Historial: el detalle de una compra cerrada muestra el subtotal por tienda de lo comprado (con la cantidad de productos), antes de la lista. Los subtotales suman el Total gastado.

## 1.22.0 — 14 de diciembre de 2026
- Comprar: cada tienda muestra en su encabezado el subtotal de lo ya comprado ahí, junto a «N de M» (por ejemplo «3 de 5 · S/ 42.50»). El Total de abajo es la suma de esos subtotales.

## 1.21.0 — 12 de diciembre de 2026
- Ícono nuevo de tienda (local con toldo de colores y carrito) en todo lo que es tienda: Maestros → Tiendas (pestaña y renglones), «Pasar a otra tienda» en Planear y en Comprar, «Tienda para todos» en Planear y la etiqueta de tienda.

## 1.20.1 — 12 de diciembre de 2026
- Mac: «Enviar a los equipos» (Maestros → ⚙︎) lleva el ícono nuevo de subir, una nube azul con flecha hacia arriba.

## 1.20.0 — 12 de diciembre de 2026
- Ícono nuevo de Guardar/Salvar en todas las pantallas: flecha blanca hacia la bandeja en un círculo azul (antes, salvavidas naranja). En Comprar, el producto confirmado se resalta en azul.

## 1.19.1 — 11 de diciembre de 2026
- Android: se permite la conexión http con la Mac, sin la cual el teléfono no podía sincronizar.

## 1.19.0 — 11 de diciembre de 2026
- La app pasa a llamarse **ZerShopping** (antes ZerCompras): nombre bajo el ícono, barra de arriba, ventana y menú de la Mac, «Acerca de», mensajes y documentación. Los datos, la carpeta del proyecto, el repositorio y los identificadores internos no cambian.
- Sincroniza igual con equipos que todavía tienen la versión anterior.

## 1.18.1 — 11 de diciembre de 2026
- App de Mac (Flutter): el título de la barra también va en dos líneas, «ZerCompras» y debajo la versión, como en el iPhone. La ventana sigue titulada «ZerCompras - v…».

## 1.18.0 — 11 de diciembre de 2026
- iPhone (y celulares): la barra de arriba muestra «ZerCompras» y, debajo, la versión en letra chica, para que no se corte en la barra angosta. En Mac e iPad sigue «ZerCompras - v…» en una línea.

## 1.17.5 — 10 de diciembre de 2026
- iPhone/iPad nativo: las flechitas de las pestañas de Maestros ahora aparecen (se mide la posición de la primera y la última pestaña).

## 1.17.4 — 10 de diciembre de 2026
- Flutter: las flechitas de las pestañas de Maestros ahora aparecen apenas se abre la pantalla (antes solo después de mover la fila).

## 1.17.3 — 10 de diciembre de 2026
- Corregido el error de compilación de Flutter en las flechitas de las pestañas (1.17.2).

## 1.17.2 — 10 de diciembre de 2026
- Maestros en iPhone (app nativa): las pestañas (Productos, Categorías, Tiendas, Unidades, Monedas) ya no se aprietan en un control segmentado ilegible; van en una fila que se desplaza de costado, con su ícono de color, como en Flutter.
- Flechitas a la izquierda y a la derecha cuando hay más pestañas hacia ese lado (también en la app Flutter).

## 1.17.1 — 9 de diciembre de 2026
- Desplegables (Categoría al agregar al plan, Producto, Tienda, Moneda…): si hay más opciones de las que entran en la ventana, la lista se desplaza (rueda, arrastre o barra) y la elegida o la buscada por letra queda a la vista. Solo app Flutter; en iPhone/iPad nativo el menú de iOS ya se desplazaba.

## 1.17.0 — 6 de diciembre de 2026
- «Acerca de»: tocar el nombre de la app (arriba a la izquierda) abre una ventana con el título, el autor (Sergio Carranza), la versión y el lenguaje (Dart/Flutter o Swift/SwiftUI). Tocar la ventana la cierra.
- En la Mac, la bitácora de cambios se abre con el ícono del libro junto al nombre (antes también tocando el nombre).

## 1.16.2 — 6 de diciembre de 2026
- Planear (detalle del plan): las tiendas empiezan replegadas y funcionan como acordeón: al abrir una tienda se repliegan las demás. El ojo de arriba despliega o repliega todas.
- Al agregar un producto se abre solo su tienda; al moverlo a otra tienda se queda abierta la tienda en la que se estaba trabajando.

## 1.16.1 — 6 de diciembre de 2026
- Maestros/Tiendas: el número entre paréntesis indica cuántos productos de los planes abiertos faltan comprar en esa tienda (no cuenta lo ya marcado como comprado en la compra en curso, y usa la tienda que tenga ahí).

## 1.16.0 — 6 de diciembre de 2026
- Sincronización automática: el iPhone/iPad (y Android) sincronizan solos al abrir ZerCompras y cada 30 segundos mientras está abierta.
- En la Mac, Maestros → ⚙︎ → «Enviar a los equipos»: los iPhone/iPad con la app abierta sincronizan en unos segundos. También cuando otro equipo le suma datos a la Mac.
- Aviso «Llegaron N datos nuevos de la Mac»; si no llegó nada, las pantallas no se recargan.

## 1.15.0 — 6 de diciembre de 2026
- App de Mac: la ventana abre de 600 de ancho × 750 de alto, centrada (se puede cambiar de tamaño).

## 1.14.1 — 6 de diciembre de 2026
- El ícono de la pestaña Planear pasa a naranja: el azul no se leía sobre el fondo gris.

## 1.14.0 — 6 de diciembre de 2026
- Planear: el ＋ para agregar producto pasa a la barra de arriba; ya no flota abajo tapando la lista cuando es larga (en iPhone/iPad nativo ya estaba arriba).
- Todos los íconos son de color, según su función: ＋ verde, eliminar rojo, ojo azul, sincronizar celeste, tiendas naranja, categorías morado, unidades verde azulado, monedas ámbar, planes índigo, historial marrón, mover de tienda violeta, ajustes y flechas gris azulado, predeterminada dorado.

## 1.13.0 — 6 de diciembre de 2026
- Bitácora de cambios dentro de la app de Mac: tocar el título «ZerCompras - v…» o el ícono del libro junto a él. No aparece en iPhone, iPad, Android ni web.
- El proyecto queda en un solo repositorio de GitHub (sergiocarranza/zercompras, privado): la app SwiftUI pasó a `zercompras/ZerCompras-iOS`.

## 1.12.2
- Los ＋ de los encabezados (categorías, tiendas) quedan alineados y pegados al borde derecho, en una sola columna.

## 1.12.1
- Maestros: la cantidad de elementos aparece entre paréntesis; los ＋ alineados a la derecha.

## 1.12.0
- Comprar: aparece el teclado para el precio; casilla resuelto/pendiente a la derecha del precio; filas más compactas.
- Maestros/Productos: la categoría es un enlace azul subrayado que despliega o repliega; la cantidad va junto al nombre.
- Categorías, Tiendas, Unidades y Monedas: filas más bajas y la cantidad al medio, para tocar el ＋ con facilidad.

## 1.11.3
- El título de la barra superior va pegado a la izquierda y más chico.

## 1.11.2
- Comprar: Cancelar (X roja, a la izquierda) y Salvar (salvavidas naranja, a la derecha) en cada producto planeado.

## 1.11.0
- Un ＋ en cada encabezado de categoría o tienda agrega un elemento en ese grupo.
- El ojo (desplegar/replegar todo) pasa a la izquierda de las pestañas y el ＋ a la derecha.

## 1.10.2
- El aviso de abajo (con «Deshacer») ya no se queda pegado: desaparece a los 5 segundos.

## 1.10.1
- El ojo aparece en todas las pestañas de Maestros: muestra u oculta los detalles.

## 1.10.0
- Comprar: se elige cuál plan abierto se va a comprar.
- Para agregar siempre hay un ícono ＋; se quitaron los botones «Agregar producto», «Agregar categoría», etc.

## 1.9.0
- Maestros/Productos: categorías replegadas que se abren de a una (acordeón).
- ＋ a la izquierda de las pestañas y un ojo a la derecha para desplegar o replegar todo.

## 1.8.2
- La barra de pestañas de abajo siempre visible, también dentro de un plan o una compra.
- Barra superior: «ZerCompras - v<versión>».

## 1.8.1
- La ventana para agregar al plan pide, en orden: Categoría, Producto, Cantidad y Tienda.

## 1.8.0
- Al agregar un producto al plan se abre una ventana para la categoría, la tienda y la cantidad.

## 1.7.3
- Planear y Comprar: ya no se repite el nombre de la tienda en cada fila.
- Íconos de Salvar (salvavidas naranja) y Cancelar (X roja gruesa).

## 1.7.2
- La versión aparece en la barra superior; Planear y Comprar muestran las tiendas replegadas.

## 1.7.1
- Corregido el error «duplicate column name: descripcion» al abrir la app de Mac.

## 1.7.0
- Al agregar productos al plan, las categorías aparecen replegadas.
- Comprar muestra todos los productos del plan, agrupados por tienda y replegados.
- Las tiendas se sincronizan.
- Maestro de unidades: Kilo = Kg, Gramos = g, Unidad = und, Paquete = Paq, Bolsa = Bag.

## 1.6.0
- Descripción opcional al agregar un producto a un plan.

## Antes de 1.6.0
- Versiones iniciales: planes, compras, historial, maestros, monedas y sincronización Mac ↔ iPhone/iPad (sin detalle en esta bitácora).
