// Diálogos y piezas reutilizadas por varias pantallas.

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'colores_iconos.dart';

import '../datos/conexion.dart';
import '../datos/modelos.dart';
import '../datos/repositorio.dart';
import '../util/formato.dart';
import 'servidor.dart';

/// Datos en uso: este equipo o el servidor central (ver datos/conexion.dart).
Almacen get repo => Conexion.actual;

void avisar(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensaje)));
}

/// Ejecuta [accion] y, si falla, muestra el mensaje. Devuelve true si salió bien.
Future<bool> intentar(BuildContext context, Future<void> Function() accion) async {
  try {
    await accion();
    return true;
  } on ErrorZer catch (e) {
    if (context.mounted) avisar(context, e.mensaje);
  } catch (e) {
    if (context.mounted) avisar(context, 'Error: $e');
  }
  return false;
}

Future<bool> confirmar(BuildContext context, String titulo, String mensaje,
    {String si = 'Sí', String no = 'No'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> pedirTexto(BuildContext context, String titulo,
    {String inicial = '', String etiqueta = 'Nombre'}) {
  final ctl = TextEditingController(text: inicial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: TextField(
        controller: ctl,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: etiqueta),
        onSubmitted: (v) => Navigator.pop(c, v),
      ),
      actions: [
        BotonCancelar(alTocar: () => Navigator.pop(c)),
        BotonGuardar(alTocar: () => Navigator.pop(c, ctl.text)),
      ],
    ),
  );
}

/// Ícono de guardar: flecha blanca hacia la bandeja, en un círculo azul (assets/iconos/guardar.png;
/// el mismo que ~/ClaudeRoot/iconos/guardar.png y que la imagen «Guardar» de la app SwiftUI).
class IconoGuardar extends StatelessWidget {
  final double tamano;
  const IconoGuardar({super.key, this.tamano = 22});
  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/iconos/guardar.png', width: tamano, height: tamano, filterQuality: FilterQuality.medium);
}

/// Ícono de tienda: local con toldo de colores y carrito (assets/iconos/tienda.png; el mismo que la imagen
/// «Tienda» de la app SwiftUI). Se usa en todo lo que es tienda: Maestros → Tiendas, pasar a otra tienda, etc.
class IconoTienda extends StatelessWidget {
  final double tamano;
  const IconoTienda({super.key, this.tamano = 22});
  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/iconos/tienda.png', width: tamano, height: tamano, filterQuality: FilterQuality.medium);
}

/// Ícono de cancelar: una «X» gruesa roja.
class IconoCancelar extends StatelessWidget {
  final double tamano;
  const IconoCancelar({super.key, this.tamano = 20});
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: tamano, child: CustomPaint(painter: _PintarX(const Color(0xFFE53935))));
}

class _PintarX extends CustomPainter {
  final Color color;
  _PintarX(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = s.width * 0.2
      ..strokeCap = StrokeCap.round;
    final m = s.width * 0.18;
    canvas.drawLine(Offset(m, m), Offset(s.width - m, s.height - m), p);
    canvas.drawLine(Offset(s.width - m, m), Offset(m, s.height - m), p);
  }

  @override
  bool shouldRepaint(_PintarX o) => o.color != color;
}

/// Botón «Guardar» de los diálogos (ícono azul de guardar).
class BotonGuardar extends StatelessWidget {
  final VoidCallback? alTocar;
  final String texto;
  const BotonGuardar({super.key, required this.alTocar, this.texto = 'Guardar'});
  @override
  Widget build(BuildContext context) =>
      FilledButton.tonalIcon(onPressed: alTocar, icon: const IconoGuardar(), label: Text(texto));
}

/// Botón «Cancelar» de los diálogos («X» gruesa roja).
class BotonCancelar extends StatelessWidget {
  final VoidCallback? alTocar;
  const BotonCancelar({super.key, required this.alTocar});
  @override
  Widget build(BuildContext context) =>
      TextButton.icon(onPressed: alTocar, icon: const IconoCancelar(), label: const Text('Cancelar'));
}

/// Botón chico para pasar un renglón a otra tienda (el nombre de la tienda ya está en el encabezado del grupo).
class BotonMoverTienda extends StatelessWidget {
  final List<Tienda> tiendas;
  final int? tiendaId;
  final ValueChanged<int?> alCambiar;
  const BotonMoverTienda({super.key, required this.tiendas, required this.tiendaId, required this.alCambiar});

  @override
  Widget build(BuildContext context) => MenuConLetras<int>(
        opciones: [
          const OpcionMenu(0, 'Sin tienda'),
          for (final t in tiendas) OpcionMenu(t.id, t.nombre),
        ],
        seleccionado: tiendaId ?? 0,
        alElegir: (v) => alCambiar(v == 0 ? null : v),
        boton: (context, abrirCerrar) => IconButton(
          tooltip: 'Pasar a otra tienda',
          visualDensity: VisualDensity.compact,
          icon: const IconoTienda(tamano: 24),
          onPressed: abrirCerrar,
        ),
      );
}

/// Botón «＋» (para agregar algo): solo el ícono, con su descripción al pasar el puntero.
class BotonMas extends StatelessWidget {
  final String tooltip;
  final VoidCallback? alTocar;
  const BotonMas({super.key, required this.tooltip, required this.alTocar});

  @override
  Widget build(BuildContext context) =>
      IconButton.filled(tooltip: tooltip, iconSize: 30, icon: const Icon(Icons.add), onPressed: alTocar);
}

/// Botón flotante «＋» (abajo a la derecha).
class FlotanteMas extends StatelessWidget {
  final String tooltip;
  final VoidCallback? alTocar;
  const FlotanteMas({super.key, required this.tooltip, required this.alTocar});

  @override
  Widget build(BuildContext context) =>
      FloatingActionButton(tooltip: tooltip, onPressed: alTocar, child: const Icon(Icons.add, size: 30));
}

/// «3 producto(s) · ingresado en el iPhone» (sin el equipo si el dato vino con la app).
String detalleConEquipo(String detalle, String origen) =>
    origen.isEmpty ? detalle : '$detalle · ingresado en ${nombreDeEquipo(origen)}';

/// Botón «ojo» para desplegar o replegar todos los grupos de una lista. Ojo abierto: todo (o algo) está
/// replegado y al tocarlo se despliega todo. Ojo cerrado: todo está desplegado y al tocarlo se repliega todo.
class BotonOjo extends StatelessWidget {
  final bool todoAbierto;
  final VoidCallback? alTocar;
  const BotonOjo({super.key, required this.todoAbierto, required this.alTocar});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: todoAbierto ? 'Replegar todo' : 'Desplegar todo',
        icon: Icon(todoAbierto ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: ColoresIcono.ver),
        onPressed: alTocar,
      );
}

/// Despliega o repliega todos los grupos: si ya están todos abiertos, los cierra; si no, los abre todos.
void alternarTodos<K>(Set<K> abiertos, Iterable<K> todos) {
  final todosAbiertos = todos.isNotEmpty && todos.every(abiertos.contains);
  if (todosAbiertos) {
    abiertos.clear();
  } else {
    abiertos.addAll(todos);
  }
}

/// Lo que cada pestaña de Maestros ofrece a la fila de pestañas: «＋» (agregar) y, si tiene grupos, el ojo.
class AccionesLista extends ChangeNotifier {
  VoidCallback? agregar;
  bool agrupada = false;
  bool todoAbierto = false;
  VoidCallback? alternarTodo;

  bool _cerrada = false;

  /// Avisa a la fila de pestañas (después del cuadro actual, para no hacerlo en medio de una construcción).
  void avisar() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_cerrada) notifyListeners();
      });

  @override
  void dispose() {
    _cerrada = true;
    super.dispose();
  }
}

/// Productos de una tienda (id 0 = «Sin tienda»).
typedef GrupoTienda = ({int id, String nombre, List<Item> items});

/// Agrupa renglones por tienda: tiendas en orden alfabético y «Sin tienda» al final.
List<GrupoTienda> agruparPorTienda(List<Item> items) {
  final grupos = <int, List<Item>>{};
  final nombres = <int, String>{};
  for (final it in items) {
    final k = it.tiendaId ?? 0;
    grupos.putIfAbsent(k, () => []).add(it);
    nombres[k] = it.tiendaId == null ? 'Sin tienda' : (it.tienda ?? 'Tienda');
  }
  final orden = grupos.keys.toList()
    ..sort((a, b) {
      if (a == 0 || b == 0) return a == 0 ? (b == 0 ? 0 : 1) : -1;
      return compararTexto(nombres[a]!, nombres[b]!);
    });
  return [for (final k in orden) (id: k, nombre: nombres[k]!, items: grupos[k]!)];
}

/// Encabezado de un grupo que se abre y se cierra con un toque (categorías, tiendas).
class EncabezadoPlegable extends StatelessWidget {
  final String titulo;
  final bool abierto;
  final VoidCallback alTocar;
  /// Texto a la derecha (por ejemplo «2 de 5»).
  final String? detalle;
  /// Algo más a la derecha (por ejemplo una marca de «completo»).
  final Widget? extra;
  /// «＋» propio del grupo: agrega un elemento en ese grupo (no abre ni cierra el grupo).
  final VoidCallback? alAgregar;
  final String tooltipAgregar;
  /// Título como enlace (azul y subrayado).
  final bool enlace;
  const EncabezadoPlegable({
    super.key,
    required this.titulo,
    required this.abierto,
    required this.alTocar,
    this.detalle,
    this.extra,
    this.alAgregar,
    this.tooltipAgregar = 'Agregar',
    this.enlace = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, alAgregar == null ? 12 : 4, alAgregar == null ? 16 : 0, alAgregar == null ? 12 : 4),
          child: Row(children: [
            Icon(abierto ? Icons.expand_more : Icons.chevron_right, color: ColoresIcono.ver),
            const SizedBox(width: 8),
            // El título y, a su lado, la cantidad ocupan todo el ancho libre; así el «＋» queda siempre pegado al
            // borde derecho, en la misma columna en todas las filas.
            Expanded(
              child: Row(children: [
                Flexible(
                  child: Text(titulo,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall?.copyWith(
                        color: enlace ? const Color(0xFF1E88E5) : tema.colorScheme.primary,
                        decoration: enlace ? TextDecoration.underline : null,
                        decorationColor: const Color(0xFF1E88E5),
                        fontWeight: FontWeight.w600,
                      )),
                ),
                if (detalle != null) ...[
                  const SizedBox(width: 10),
                  Text(detalle!, style: tema.textTheme.bodySmall),
                ],
              ]),
            ),
            if (extra != null) ...[const SizedBox(width: 8), extra!],
            if (alAgregar != null)
              IconButton(
                tooltip: tooltipAgregar,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.add_circle_outline, color: ColoresIcono.agregar),
                onPressed: alAgregar,
              ),
          ]),
        ),
      ),
    );
  }
}

/// Descripción de un renglón (marca, tamaño…). Con [alTocar] se puede editar; vacía muestra «Agregar descripción».
class TextoDescripcion extends StatelessWidget {
  final String texto;
  final VoidCallback? alTocar;
  const TextoDescripcion(this.texto, {super.key, this.alTocar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (texto.isEmpty && alTocar == null) return const SizedBox.shrink();
    final vacia = texto.isEmpty;
    final estilo = tema.textTheme.bodySmall?.copyWith(
      color: vacia ? tema.colorScheme.primary : tema.colorScheme.onSurfaceVariant,
      fontStyle: vacia ? FontStyle.normal : FontStyle.italic,
    );
    final contenido = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(vacia ? Icons.add : Icons.notes, size: 14, color: vacia ? ColoresIcono.agregar : ColoresIcono.nota),
        const SizedBox(width: 4),
        Flexible(child: Text(vacia ? 'Agregar descripción' : texto, style: estilo)),
      ]),
    );
    if (alTocar == null) return contenido;
    return InkWell(
      onTap: alTocar,
      borderRadius: BorderRadius.circular(4),
      child: Tooltip(message: 'Descripción', child: contenido),
    );
  }
}

/// Pide una cantidad (> 0). Devuelve null si se cancela.
Future<double?> pedirCantidad(BuildContext context, double actual, String unidad) {
  final ctl = TextEditingController(text: cantidad(actual));
  String? error;
  return showDialog<double>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setDlg) {
        void aceptar() {
          final v = leerNumero(ctl.text);
          if (v == null || v <= 0) {
            setDlg(() => error = 'Escribí un número mayor que cero');
            return;
          }
          Navigator.pop(c, v);
        }

        return AlertDialog(
          title: const Text('Cantidad'),
          content: TextField(
            controller: ctl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(suffixText: unidad, errorText: error),
            onSubmitted: (_) => aceptar(),
          ),
          actions: [
            BotonCancelar(alTocar: () => Navigator.pop(c)),
            BotonGuardar(alTocar: aceptar),
          ],
        );
      },
    ),
  );
}

/// Control compacto − cantidad + (tocar el número permite escribirla).
class ControlCantidad extends StatelessWidget {
  final double valor;
  final String unidad;
  final ValueChanged<double> alCambiar;
  const ControlCantidad({super.key, required this.valor, required this.unidad, required this.alCambiar});

  @override
  Widget build(BuildContext context) {
    final paso = valor >= 1 ? 1.0 : 0.25;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove_circle_outline, color: ColoresIcono.borrar),
          tooltip: 'Menos',
          onPressed: valor - paso > 0 ? () => alCambiar(valor - paso) : null,
        ),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () async {
            final v = await pedirCantidad(context, valor, unidad);
            if (v != null) alCambiar(v);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Text(
                cantidadConUnidad(valor, unidad),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add_circle_outline, color: ColoresIcono.agregar),
          tooltip: 'Más',
          onPressed: () => alCambiar(valor + paso),
        ),
      ],
    );
  }
}

/// Una opción de un desplegable.
class OpcionMenu<T> {
  final T valor;
  final String etiqueta;
  const OpcionMenu(this.valor, this.etiqueta);
}

/// Desplegable que se maneja también con el teclado: escribiendo la primera letra se va a la primera opción que
/// empieza con esa letra, y repitiéndola se avanza a la siguiente (sin distinguir mayúsculas ni acentos).
/// Con el botón enfocado (Tab), una letra abre el desplegable en esa opción. Lo usan todos los desplegables de datos.
class MenuConLetras<T> extends StatefulWidget {
  final List<OpcionMenu<T>> opciones;
  final T? seleccionado;
  final ValueChanged<T> alElegir;
  /// El botón que abre el desplegable; recibe la acción para abrir o cerrar.
  final Widget Function(BuildContext context, VoidCallback abrirCerrar) boton;
  const MenuConLetras({
    super.key,
    required this.opciones,
    required this.seleccionado,
    required this.alElegir,
    required this.boton,
  });

  @override
  State<MenuConLetras<T>> createState() => _MenuConLetrasState<T>();
}

class _MenuConLetrasState<T> extends State<MenuConLetras<T>> {
  final _menu = MenuController();
  final List<FocusNode> _focos = [];
  // La lista se desplaza cuando tiene más opciones de las que entran en la ventana.
  final _desplazamiento = ScrollController();

  void _ajustarFocos() {
    while (_focos.length < widget.opciones.length) {
      _focos.add(FocusNode());
    }
    while (_focos.length > widget.opciones.length) {
      _focos.removeLast().dispose();
    }
  }

  @override
  void dispose() {
    for (final f in _focos) {
      f.dispose();
    }
    _desplazamiento.dispose();
    super.dispose();
  }

  /// Enfoca la opción [i] y desplaza la lista para que se vea.
  void _enfocar(int i) {
    _focos[i].requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _focos[i].context;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(c, alignment: 0.5, duration: const Duration(milliseconds: 120));
      }
    });
  }

  /// Letra o número escrito (null si la tecla no es una letra).
  String? _letra(KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return null;
    final c = sinAcentos(e.character ?? '');
    return c.length == 1 && RegExp(r'[a-z0-9ñ]').hasMatch(c) ? c : null;
  }

  /// Enfoca la siguiente opción (después de [desde]) que empieza con [letra].
  bool _irA(String letra, int desde) {
    final n = widget.opciones.length;
    for (var k = 1; k <= n; k++) {
      final i = (desde + k) % n;
      if (sinAcentos(widget.opciones[i].etiqueta).startsWith(letra)) {
        _enfocar(i);
        return true;
      }
    }
    return false;
  }

  int get _indiceSeleccionado => widget.opciones.indexWhere((o) => o.valor == widget.seleccionado);

  void _abrir({String? letra}) {
    _menu.open();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _focos.isEmpty) return;
      final sel = _indiceSeleccionado;
      if (letra == null || !_irA(letra, sel < 0 ? -1 : sel)) _enfocar(sel < 0 ? 0 : sel);
    });
  }

  void _abrirCerrar() => _menu.isOpen ? _menu.close() : _abrir();

  @override
  Widget build(BuildContext context) {
    _ajustarFocos();
    final sel = _indiceSeleccionado;
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, e) {
            final l = _letra(e);
            if (l == null) return KeyEventResult.ignored;
            _irA(l, _focos.indexWhere((f) => f.hasFocus));
            return KeyEventResult.handled;
          },
          // Alto máximo: 60 % de la ventana; si hay más opciones, la lista se desplaza (rueda, arrastre o barra).
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
            child: Scrollbar(
              controller: _desplazamiento,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _desplazamiento,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < widget.opciones.length; i++)
                      MenuItemButton(
                        focusNode: _focos[i],
                        leadingIcon: Icon(i == sel ? Icons.check : null, size: 18, color: ColoresIcono.agregar),
                        onPressed: () => widget.alElegir(widget.opciones[i].valor),
                        child: Text(widget.opciones[i].etiqueta),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, e) {
          final l = _letra(e);
          if (l == null || _menu.isOpen) return KeyEventResult.ignored;
          _abrir(letra: l);
          return KeyEventResult.handled;
        },
        child: widget.boton(context, _abrirCerrar),
      ),
    );
  }
}

/// Selector de tienda en forma de chip con desplegable (incluye «Sin tienda»; se maneja con la primera letra).
class SelectorTienda extends StatelessWidget {
  final List<Tienda> tiendas;
  final int? tiendaId;
  final ValueChanged<int?> alCambiar;
  const SelectorTienda({super.key, required this.tiendas, required this.tiendaId, required this.alCambiar});

  @override
  Widget build(BuildContext context) {
    String nombre = 'Sin tienda';
    for (final t in tiendas) {
      if (t.id == tiendaId) nombre = t.nombre;
    }
    final esquema = Theme.of(context).colorScheme;
    return MenuConLetras<int>(
      opciones: [
        const OpcionMenu(0, 'Sin tienda'),
        for (final t in tiendas) OpcionMenu(t.id, t.nombre),
      ],
      seleccionado: tiendaId ?? 0,
      alElegir: (v) => alCambiar(v == 0 ? null : v),
      boton: (context, abrirCerrar) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: abrirCerrar,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: tiendaId == null ? esquema.surfaceContainerHighest : esquema.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const IconoTienda(tamano: 16),
              const SizedBox(width: 4),
              Flexible(
                child: Text(nombre, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium),
              ),
              const Icon(Icons.arrow_drop_down, size: 16, color: ColoresIcono.info),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de formulario con desplegable (por ejemplo «Categoría»), que se maneja con la primera letra.
class CampoDesplegable<T> extends StatelessWidget {
  final String etiqueta;
  final List<OpcionMenu<T>> opciones;
  final T? valor;
  final ValueChanged<T> alCambiar;
  final bool autofocus;
  /// Texto gris que se ve mientras no hay nada elegido.
  final String? pista;
  const CampoDesplegable({
    super.key,
    required this.etiqueta,
    required this.opciones,
    required this.valor,
    required this.alCambiar,
    this.autofocus = false,
    this.pista,
  });

  @override
  Widget build(BuildContext context) {
    String texto = '';
    for (final o in opciones) {
      if (o.valor == valor) texto = o.etiqueta;
    }
    return MenuConLetras<T>(
      opciones: opciones,
      seleccionado: valor,
      alElegir: alCambiar,
      boton: (context, abrirCerrar) => InkWell(
        autofocus: autofocus,
        borderRadius: BorderRadius.circular(4),
        onTap: abrirCerrar,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: etiqueta,
            suffixIcon: const Icon(Icons.arrow_drop_down, color: ColoresIcono.info),
          ),
          child: texto.isEmpty && pista != null
              ? Text(pista!, style: TextStyle(color: Theme.of(context).hintColor))
              : Text(texto),
        ),
      ),
    );
  }
}

/// Mensaje centrado para listas vacías.
class Vacio extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Widget? accion;
  const Vacio({super.key, required this.icono, required this.texto, this.accion});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(texto, textAlign: TextAlign.center),
              if (accion != null) ...[const SizedBox(height: 16), accion!],
            ],
          ),
        ),
      );
}

/// Tipo de equipo según el origen guardado en cada dato.
enum TipoEquipo { computadora, celular, tablet }

TipoEquipo? tipoDeEquipo(String origen) => switch (origen) {
      'mac' || 'web' || 'windows' || 'linux' => TipoEquipo.computadora,
      'iphone' || 'android' => TipoEquipo.celular,
      'ipad' || 'android-tablet' => TipoEquipo.tablet,
      _ => null,
    };

String nombreDeEquipo(String origen) => switch (origen) {
      'mac' => 'la Mac',
      'iphone' => 'el iPhone',
      'ipad' => 'el iPad',
      'android' => 'el celular Android',
      'android-tablet' => 'la tablet Android',
      'web' => 'la web',
      _ => origen,
    };

/// Ícono de color del equipo donde se ingresó un dato: computadora azul, celular verde, tablet naranja.
/// Los datos que vienen con la app (sin origen) no llevan ícono. Igual que IconoOrigen en la app iOS.
class IconoOrigen extends StatelessWidget {
  final String origen;
  final double lado;
  const IconoOrigen(this.origen, {super.key, this.lado = 16});

  @override
  Widget build(BuildContext context) {
    final t = tipoDeEquipo(origen);
    if (t == null) return SizedBox(width: lado);
    final (icono, color) = switch (t) {
      TipoEquipo.computadora => (Icons.computer, const Color(0xFF1E88E5)),
      TipoEquipo.celular => (Icons.smartphone, const Color(0xFF43A047)),
      TipoEquipo.tablet => (Icons.tablet_mac, const Color(0xFFFB8C00)),
    };
    return Tooltip(
      message: 'Ingresado en ${nombreDeEquipo(origen)}',
      child: Icon(icono, size: lado, color: color),
    );
  }
}

/// Botón ↻ de la barra de arriba: sincroniza con la Mac (en la Mac, abre la pantalla de sincronización).
class BotonSincronizar extends StatefulWidget {
  const BotonSincronizar({super.key});

  @override
  State<BotonSincronizar> createState() => _BotonSincronizarState();
}

class _BotonSincronizarState extends State<BotonSincronizar> {
  bool _trabajando = false;

  Future<void> _pulsar() async {
    if (Conexion.esMac || await Conexion.direccionMac() == null) {
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaSincronizar()));
      return;
    }
    setState(() => _trabajando = true);
    try {
      final r = await Conexion.sincronizar();
      if (mounted) avisar(context, textoResultado(r));
    } on ErrorZer catch (e) {
      if (mounted) avisar(context, e.mensaje);
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: Conexion.esMac ? 'Sincronización' : 'Sincronizar con la Mac',
        onPressed: _trabajando ? null : _pulsar,
        icon: _trabajando
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Conexion.esMac ? Icons.wifi_tethering : Icons.sync, color: ColoresIcono.sincronizar),
      );
}


/// Envuelve algo que se desplaza de costado (por ejemplo, un TabBar con isScrollable) y muestra una flechita a la
/// izquierda o a la derecha cuando hay más contenido hacia ese lado. Gemelo en Swift: PestanasMaestros (MaestrosVista).
class DesplazableConFlechas extends StatefulWidget {
  final Widget child;
  const DesplazableConFlechas({super.key, required this.child});

  @override
  State<DesplazableConFlechas> createState() => _DesplazableConFlechasState();
}

class _DesplazableConFlechasState extends State<DesplazableConFlechas> {
  bool _izquierda = false;
  bool _derecha = false;

  bool _medir(ScrollMetrics m) {
    if (m.axis != Axis.horizontal) return false;
    final izq = m.extentBefore > 1, der = m.extentAfter > 1;
    if (izq != _izquierda || der != _derecha) {
      void aplicar() {
        if (!mounted) return;
        setState(() {
          _izquierda = izq;
          _derecha = der;
        });
      }

      // En medio del armado de la pantalla no se puede redibujar: se deja para el final de ese mismo cuadro.
      // Fuera de eso (el aviso de medidas llega después del cuadro, o al desplazar) se redibuja ya; antes quedaba
      // esperando un cuadro que nunca llegaba y las flechas no aparecían.
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => aplicar());
      } else {
        aplicar();
      }
    }
    return false;
  }

  Widget _flecha(IconData icono, Alignment desde) {
    final fondo = Theme.of(context).colorScheme.surface;
    return IgnorePointer(
      child: Container(
        width: 18,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: desde, end: -desde, colors: [fondo, fondo.withValues(alpha: 0)]),
        ),
        child: Icon(icono, size: 18, color: ColoresIcono.ver),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _medir(n.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _medir(n.metrics),
          child: Stack(
            children: [
              widget.child,
              if (_izquierda)
                Positioned(left: 0, top: 0, bottom: 0, child: _flecha(Icons.chevron_left, Alignment.centerLeft)),
              if (_derecha)
                Positioned(right: 0, top: 0, bottom: 0, child: _flecha(Icons.chevron_right, Alignment.centerRight)),
            ],
          ),
        ),
      );
}


/// v1.25.0: número consecutivo de cada renglón (1, 2, 3…) en el orden en que se muestran: por tienda, como
/// agruparPorTienda, y dentro de cada tienda en su orden. Cuenta también las tiendas replegadas.
Map<int, int> numerarPorTienda(List<Item> items) {
  final n = <int, int>{};
  var k = 0;
  for (final g in agruparPorTienda(items)) {
    for (final it in g.items) {
      n[it.id] = ++k;
    }
  }
  return n;
}

/// El número del renglón, a la izquierda del producto («3.»). Gemelo: NumeroFila en Comunes.swift.
class NumeroFila extends StatelessWidget {
  final int? numero;
  const NumeroFila(this.numero, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 28,
        child: Text(numero == null ? '' : '$numero.',
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.outline, fontFeatures: const [FontFeature.tabularFigures()])),
      );
}

/// v1.26.0: ícono de archivar (tres carpetas archivadoras; assets/iconos/archivar.png, de ~/ClaudeRoot/iconos).
/// Gemelo: IconoArchivar en Comunes.swift.
class IconoArchivar extends StatelessWidget {
  final double tamano;
  const IconoArchivar({super.key, this.tamano = 24});
  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/iconos/archivar.png', width: tamano, height: tamano, filterQuality: FilterQuality.medium);
}

/// v1.27.0: los productos de un plan o de una compra, agrupados por tienda y numerados 1, 2, 3…, para mostrarlos
/// desplegados debajo de su fila (Planear y Historial). [simbolo] ≠ null: muestra precios y el subtotal de cada
/// tienda. v1.30.0: se ven solo las tiendas; los productos de cada una aparecen al tocarla.
/// Gemelo: ProductosPorTienda en Comunes.swift.
class ProductosPorTienda extends StatefulWidget {
  final List<Item> items;
  final String? simbolo;
  const ProductosPorTienda({super.key, required this.items, this.simbolo});

  @override
  State<ProductosPorTienda> createState() => _ProductosPorTiendaState();
}

class _ProductosPorTiendaState extends State<ProductosPorTienda> {
  final Set<int> _abiertas = {};

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final simbolo = widget.simbolo;
    final tema = Theme.of(context);
    final numeros = numerarPorTienda(items);
    final chico = tema.textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in agruparPorTienda(items)) ...[
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(() {
              if (!_abiertas.remove(g.id)) _abiertas.add(g.id);
            }),
            child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Row(children: [
              Icon(_abiertas.contains(g.id) ? Icons.expand_more : Icons.chevron_right, size: 18, color: ColoresIcono.ver),
              const SizedBox(width: 2),
              const IconoTienda(tamano: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(g.nombre, style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
              Text(
                [
                  g.items.length == 1 ? '1 producto' : '${g.items.length} productos',
                  if (simbolo != null) montoConMoneda(g.items.fold<double>(0, (s, i) => s + (i.precio ?? 0)), simbolo),
                ].join(' · '),
                style: chico?.copyWith(fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          ),
          if (_abiertas.contains(g.id))
          for (final it in g.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(children: [
                NumeroFila(numeros[it.id]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [it.producto, if (it.descripcion.isNotEmpty) it.descripcion].join(' · '),
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
                Text(cantidadConUnidad(it.cantidad, it.unidad), style: chico),
                if (simbolo != null) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 84,
                    child: Text(it.precio == null ? '—' : montoConMoneda(it.precio!, simbolo),
                        textAlign: TextAlign.right, style: tema.textTheme.bodyMedium),
                  ),
                ],
              ]),
            ),
        ],
      ],
    );
  }
}
