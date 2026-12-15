# ZerShopping para iPhone/iPad (SwiftUI)

App nativa paralela a la app Flutter `~/ClaudeRoot/zercompras`: mismas pantallas, mismas reglas y los mismos
datos. La versión es la misma en las dos (`zercompras/contrato/version.json`, se ve en Maestros → ☁︎).

## Abrir y compilar

1. Abrir `~/ClaudeRoot/zercompras/ZerCompras-iOS/ZerCompras.xcodeproj` en Xcode.
2. Elegir el iPhone (o un simulador) y **Run**. El equipo de firma es el mismo de Tipo de Cambio (76LQFQB8FN); el
   identificador es `com.sergiocarranza.zercompras.swift`, distinto del de la app Flutter, así pueden estar las dos
   instaladas.

**Ícono:** carrito de compras blanco sobre verde, el mismo archivo que la app Flutter
(`zercompras/assets/icono/icono.png`; `sincronizar.mjs` lo copia al AppIcon).

## Qué tiene (igual que Flutter)

| Pantalla | |
|---|---|
| **Planear** | Planes activos (varios a la vez): crear, renombrar y eliminar (deslizar). En cada plan: «＋» abre una ventana que pide categoría → producto → cantidad → tienda (y descripción opcional); el ícono de lista abre el maestro agrupado por categoría (plegadas: un toque las abre), con búsqueda y alta rápida, y al marcar cada producto se abre la misma ventana para su tienda, cantidad y descripción. Los productos del plan van agrupados por tienda, plegadas (un toque las abre); cada renglón tiene 🗑️, el nombre, una descripción opcional (marca, tamaño…; tocarla para editarla), un botón ⇄ para pasarlo a otra tienda (menú) y la cantidad (− / + o tocar para escribirla). Menú «Tienda para todos». |
| **Comprar** | Se elige un plan activo o «Comprar sin plan» (ya empezada la compra, «Plan: …» en el encabezado permite pasar a otro plan activo); queda la fecha de hoy (se cambia con el calendario del encabezado) y la moneda predeterminada (menú de moneda). Los productos van agrupados por tienda, plegadas (un toque las abre). Lo que se agrega o cambia en el plan mientras se compra entra en la compra abierta. Cada producto tiene una casilla a la izquierda y otra a la derecha que se marcan juntas, un botón ⇄ para pasarlo a otra tienda y los campos **Cantidad** y **Precio** con su rótulo (se graban al salir del campo o con «Listo»). Productos no planeados con 🛒＋; deslizar para quitar. Abajo: comprados y total. |
| **Cerrar compra** | Si quedan productos sin marcar pregunta si van a un **Plan de Compra Nuevo** («Pendientes de Compra # xxxx»). Graba y muestra **Compra # xxxx · Cerrada: dd/mm/aaaa · Total gastado**. |
| **Historial** | Compras cerradas con su total (y el total general por moneda) y el detalle de cada una. |
| **Barras** | Arriba, en cada pestaña: «ZerShopping - v<versión>». Abajo, la barra de pestañas siempre visible (también en el iPad, donde iPadOS 18 la pondría arriba); solo la tapan las ventanas que se abren desde abajo (agregar, editar). |
| **Agregar** | Siempre con el ícono **＋** (sin botones de texto). Cada categoría o tienda plegable tiene su propio ＋, que agrega en ese grupo. |
| **Maestros compactos** | Filas de poca altura. En Productos, cada categoría es un enlace azul subrayado (abre/cierra) con la cantidad a su lado y el ＋ a la derecha. En Categorías, Tiendas y Unidades la cantidad (productos, productos en planes, productos que la usan) va al medio de la fila; cada categoría tiene su ＋ para un producto nuevo en ella. |
| **Grupos plegables** | En Maestros › Productos las categorías empiezan plegadas: un toque abre una (y cierra la abierta), otro la cierra. Junto al selector de Maestros: el ojo a la izquierda y «＋» a la derecha (agrega en la lista que se ve); el ojo (abierto: despliega todo; cerrado: repliega todo). En Categorías, Tiendas, Unidades y Monedas el ojo muestra u oculta el detalle de cada fila. El mismo ojo está en el plan, en la compra y en la lista de productos. |
| **Cada producto en Comprar** | A la izquierda **Cancelar** (X roja: no se compra; deshace lo confirmado, apagada si no hay nada que deshacer) y a la derecha **Salvar** (ícono azul de guardar: confirma que se compró; queda resaltado). A la derecha del precio, una casilla **resuelto / pendiente** (el mismo estado). Filas compactas. Abajo, el total y «Cerrar compra». |
| **Diálogos** | Guardar lleva un ícono azul de guardar y Cancelar una «X» gruesa roja; los textos (nombre de plan, categoría, descripción, cantidad) se escriben en una hoja chica con esos dos botones. |
| **Historial** | Deslizar una compra a la izquierda (o mantenerla apretada) → Archivar, con confirmación; arriba, el ícono de archivo muestra las archivadas para desarchivarlas. |
| **Maestros** | Pestañas en una fila que se desplaza de costado, con flechitas si hay más a los lados. Productos (por categoría), Categorías, Tiendas, Unidades (Kilo = Kg, Gramos = g, Unidad = und, Paquete = Paq, Bolsa = Bag) y Monedas (⭐ predeterminada), todo en orden alfabético sin importar acentos. Arriba: ↻ sincronizar y ⚙︎ **Sincronizar** (dirección de la Mac). En **Nuevo producto** la categoría va primero y se elige de una lista con búsqueda: escribir la primera letra la filtra (en el iPhone no hay teclado para saltar por letra en los menús, como en Flutter en la Mac). |

## Datos y sincronización con la Mac

- Cada equipo tiene su propia base SQLite (`Application Support/zercompras.db`), con el mismo esquema que la de Flutter.
- **Sincronizar:** el botón ↻ de arriba (o Maestros → ⚙︎) manda a la Mac lo que ella no tiene y se trae lo que falta. Además sincroniza **sola** al abrirse y cada 30 s mientras está abierta, y en segundos cuando la Mac toca «Enviar a los equipos» (consulta `GET /api/aviso` cada 5 s; `Conexion.iniciarAutomatico`).
  Solo se suma: no se pisa ni se borra nada (solo se completan tienda y descripción vacías de los productos del plan). La Mac tiene que tener ZerShopping abierta; la dirección (por ejemplo
  `mi-mac.local`, o el nombre en Tailscale fuera de casa) se escribe una vez en Maestros → ⚙︎.
- Cada dato muestra dónde se ingresó: computadora azul (Mac), celular verde (iPhone), tablet naranja (iPad).

## Código

```
ZerCompras/Nucleo/      solo Foundation + SQLite3 (también se compila fuera de Xcode para el contrato)
  Almacen.swift         protocolo Almacen y ErrorZer           ↔ nucleo/lib/almacen.dart
  BaseLocal.swift       esquema, datos iniciales y consultas   ↔ nucleo/lib/repositorio_sqlite.dart
  Remoto.swift          cliente HTTP (sincronizar con la Mac)  ↔ nucleo/lib/remoto.dart
  Despachador.swift     la API: método + JSON → Almacen         ↔ nucleo/lib/api.dart
  Modelos.swift, Formato.swift, Version.swift
ZerCompras/Vistas/      SwiftUI: una pantalla por cada una de lib/pantallas/ de Flutter
Contrato/               corredor de zercompras/contrato/casos.json en Swift (línea de comandos)
```

## Mantenerla igual a Flutter

Reglas en `~/ClaudeRoot/zercompras/CLAUDE.md` y el contrato en `~/ClaudeRoot/zercompras/contrato/`.
`zsh ~/ClaudeRoot/zercompras/contrato/probar.sh` compila `Nucleo/` + `Contrato/` con `swiftc` y corre los mismos
casos que Dart, en la base local de Swift y con el cliente Swift contra el servidor Dart. La versión no se edita a
mano: `node ~/ClaudeRoot/zercompras/contrato/sincronizar.mjs`.
