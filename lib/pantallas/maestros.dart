// Maestros: productos (agrupados por categoría), categorías, tiendas, unidades y monedas.
// (En el código y en la base las categorías se siguen llamando «tipos».)
// Todas las listas van en orden alfabético (sin distinguir mayúsculas ni acentos).

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'logo.dart';
import 'servidor.dart';

/// Alta o edición de un producto. Devuelve el id guardado (o null si se cancela).
/// [tipoInicial]: categoría ya elegida al dar de alta (el «＋» de cada categoría).
Future<int?> editarProducto(BuildContext context,
    {Producto? producto, String nombreInicial = '', int? tipoInicial}) async {
  var tipos = await repo.tipos();
  var unidades = await repo.unidades();
  if (!context.mounted) return null;
  if (tipos.isEmpty) {
    avisar(context, 'Primero creá una categoría (Maestros › Categorías).');
    return null;
  }
  final nombre = TextEditingController(text: producto?.nombre ?? nombreInicial.trim());
  // La unidad se guarda como su abreviatura (la del maestro de unidades).
  String unidad = '';
  final actual = (producto?.unidad ?? '').toLowerCase();
  for (final u in unidades) {
    if (u.abreviatura.toLowerCase() == actual) unidad = u.abreviatura;
  }
  int tipoId = producto?.tipoId ?? (tipos.any((t) => t.id == tipoInicial) ? tipoInicial! : tipos.first.id);
  String? error;

  return showDialog<int>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setDlg) {
        Future<void> guardar() async {
          try {
            int id;
            if (producto == null) {
              id = await repo.crearProducto(nombre.text, tipoId, unidad);
            } else {
              await repo.editarProducto(producto.id, nombre.text, tipoId, unidad);
              id = producto.id;
            }
            if (d.mounted) Navigator.pop(d, id);
          } catch (e) {
            setDlg(() => error = e.toString());
          }
        }

        Future<void> nuevoTipo() async {
          final n = await pedirTexto(d, 'Nueva categoría');
          if (n == null) return;
          try {
            final id = await repo.crearTipo(n);
            tipos = await repo.tipos();
            setDlg(() => tipoId = id);
          } catch (e) {
            setDlg(() => error = e.toString());
          }
        }

        Future<void> nuevaUnidad() async {
          final a = await editarUnidad(d);
          if (a == null) return;
          unidades = await repo.unidades();
          setDlg(() => unidad = a);
        }

        return AlertDialog(
          title: Text(producto == null ? 'Nuevo producto' : 'Editar producto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // La categoría va primero; se elige también escribiendo su primera letra.
                Row(
                  children: [
                    Expanded(
                      child: CampoDesplegable<int>(
                        etiqueta: 'Categoría',
                        autofocus: producto == null,
                        opciones: [for (final t in tipos) OpcionMenu(t.id, t.nombre)],
                        valor: tipoId,
                        alCambiar: (v) => setDlg(() => tipoId = v),
                      ),
                    ),
                    IconButton(tooltip: 'Nueva categoría', icon: const Icon(Icons.add, color: ColoresIcono.agregar), onPressed: nuevoTipo),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombre,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CampoDesplegable<String>(
                        etiqueta: 'Unidad',
                        opciones: [
                          const OpcionMenu('', 'Sin unidad'),
                          for (final u in unidades) OpcionMenu(u.abreviatura, '${u.nombre} (${u.abreviatura})'),
                        ],
                        valor: unidad,
                        alCambiar: (v) => setDlg(() => unidad = v),
                      ),
                    ),
                    IconButton(tooltip: 'Nueva unidad', icon: const Icon(Icons.add, color: ColoresIcono.agregar), onPressed: nuevaUnidad),
                  ],
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(error!, style: TextStyle(color: Theme.of(d).colorScheme.error)),
                  ),
              ],
            ),
          ),
          actions: [
            BotonCancelar(alTocar: () => Navigator.pop(d)),
            BotonGuardar(alTocar: guardar),
          ],
        );
      },
    ),
  );
}

/// Alta o edición de una unidad. Devuelve la abreviatura guardada (o null si se cancela).
Future<String?> editarUnidad(BuildContext context, {Unidad? unidad}) {
  final nombre = TextEditingController(text: unidad?.nombre ?? '');
  final abreviatura = TextEditingController(text: unidad?.abreviatura ?? '');
  String? error;
  return showDialog<String>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setDlg) {
        Future<void> guardar() async {
          try {
            if (unidad == null) {
              await repo.crearUnidad(nombre.text, abreviatura.text);
            } else {
              await repo.editarUnidad(unidad.id, nombre.text, abreviatura.text);
            }
            if (d.mounted) Navigator.pop(d, abreviatura.text.trim());
          } catch (e) {
            setDlg(() => error = e.toString());
          }
        }

        return AlertDialog(
          title: Text(unidad == null ? 'Nueva unidad' : 'Editar unidad'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nombre,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Kilo, Litro, Docena…'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: abreviatura,
                  decoration: const InputDecoration(labelText: 'Abreviatura', hintText: 'Kg, L, doc…'),
                  onSubmitted: (_) => guardar(),
                ),
                if (unidad != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Si cambiás la abreviatura, los productos que la usan pasan a la nueva.',
                        style: Theme.of(d).textTheme.bodySmall),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(error!, style: TextStyle(color: Theme.of(d).colorScheme.error)),
                  ),
              ],
            ),
          ),
          actions: [
            BotonCancelar(alTocar: () => Navigator.pop(d)),
            BotonGuardar(alTocar: guardar),
          ],
        );
      },
    ),
  );
}

class PantallaMaestros extends StatefulWidget {
  const PantallaMaestros({super.key});

  @override
  State<PantallaMaestros> createState() => _PantallaMaestrosState();
}

class _PantallaMaestrosState extends State<PantallaMaestros> with SingleTickerProviderStateMixin {
  late final TabController _pestanas = TabController(length: 5, vsync: this)..addListener(() => setState(() {}));
  final List<AccionesLista> _acciones = List.generate(5, (_) => AccionesLista());

  @override
  void dispose() {
    _pestanas.dispose();
    for (final a in _acciones) {
      a.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
          appBar: AppBar(
            title: const TituloApp(),
            actions: [
              const BotonSincronizar(),
              IconButton(
                tooltip: 'Sincronización con la Mac',
                icon: const Icon(Icons.settings_outlined, color: ColoresIcono.info),
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaSincronizar())),
              ),
            ],
            // En la misma fila que las pestañas: a la izquierda el ojo (desplegar o replegar todo) y, a la
            // derecha, «＋» para agregar en la pestaña actual.
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(72),
              child: ListenableBuilder(
                listenable: _acciones[_pestanas.index],
                builder: (context, _) {
                  final a = _acciones[_pestanas.index];
                  return Row(
                    children: [
                      if (a.agrupada)
                        BotonOjo(todoAbierto: a.todoAbierto, alTocar: a.alternarTodo)
                      else
                        const SizedBox(width: 48),
                      Expanded(
                        // Pestañas con desplazamiento lateral; flechas a cada lado cuando hay más pestañas hacia ahí.
                        child: DesplazableConFlechas(
                          child: TabBar(
                            controller: _pestanas,
                            isScrollable: true,
                            tabAlignment: TabAlignment.center,
                            tabs: const [
                              Tab(icon: Icon(Icons.shopping_basket_outlined, color: ColoresIcono.producto), text: 'Productos'),
                              Tab(icon: Icon(Icons.category_outlined, color: ColoresIcono.categoria), text: 'Categorías'),
                              Tab(icon: IconoTienda(tamano: 24), text: 'Tiendas'),
                              Tab(icon: Icon(Icons.straighten, color: ColoresIcono.unidad), text: 'Unidades'),
                              Tab(icon: Icon(Icons.payments_outlined, color: ColoresIcono.moneda), text: 'Monedas'),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Agregar',
                        icon: const Icon(Icons.add_circle_outline, color: ColoresIcono.agregar),
                        onPressed: a.agregar,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          body: TabBarView(controller: _pestanas, children: [
            _Productos(acciones: _acciones[0]),
            _Tipos(acciones: _acciones[1]),
            _Tiendas(acciones: _acciones[2]),
            _Unidades(acciones: _acciones[3]),
            _Monedas(acciones: _acciones[4]),
          ]),
        );
}

// ------------------------------------------------------------------ productos

class _Productos extends StatefulWidget {
  final AccionesLista acciones;
  const _Productos({required this.acciones});
  @override
  State<_Productos> createState() => _ProductosState();
}

class _ProductosState extends State<_Productos> {
  List<Producto>? _productos;
  /// Categorías abiertas: empiezan todas plegadas. Abrir una cierra la que estaba abierta.
  final Set<String> _abiertas = {};

  @override
  void initState() {
    super.initState();
    widget.acciones
      ..agregar = _editar
      ..agrupada = true
      ..alternarTodo = _alternarTodas
      ..avisar();
    _cargar();
  }

  Future<void> _cargar() async {
    final ps = await repo.productos();
    if (!mounted) return;
    setState(() => _productos = ps);
    _avisar();
  }

  List<String> get _categorias => [for (final p in _productos ?? <Producto>[]) p.tipoNombre].toSet().toList();

  void _avisar() {
    final todas = _categorias;
    widget.acciones
      ..todoAbierto = todas.isNotEmpty && todas.every(_abiertas.contains)
      ..avisar();
  }

  /// Un clic abre la categoría (y cierra la que estaba abierta); otro clic la cierra.
  void _alternar(String categoria) {
    setState(() {
      if (!_abiertas.remove(categoria)) {
        _abiertas
          ..clear()
          ..add(categoria);
      }
    });
    _avisar();
  }

  void _alternarTodas() {
    setState(() => alternarTodos(_abiertas, _categorias));
    _avisar();
  }

  Future<void> _editar([Producto? p]) async {
    final id = await editarProducto(context, producto: p);
    if (id != null) await _cargar();
  }

  /// «＋» de una categoría: alta de un producto ya en esa categoría (y queda abierta para verlo).
  Future<void> _nuevoEn(int tipoId, String categoria) async {
    final id = await editarProducto(context, tipoInicial: tipoId);
    if (id == null) return;
    setState(() => _abiertas
      ..clear()
      ..add(categoria));
    await _cargar();
  }

  Future<void> _eliminar(Producto p) async {
    if (!await confirmar(context, 'Eliminar producto',
        '¿Eliminar «${p.nombre}»? También se quita de los planes. Las compras ya registradas lo conservan.')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () => repo.eliminarProducto(p.id));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final ps = _productos;
    if (ps == null) return const Center(child: CircularProgressIndicator());
    final grupos = <String, List<Producto>>{};
    for (final p in ps) {
      grupos.putIfAbsent(p.tipoNombre, () => []).add(p);
    }
    return Scaffold(
      body: ps.isEmpty
          ? const Vacio(icono: Icons.shopping_basket_outlined, texto: 'No hay productos.')
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final g in grupos.entries) ...[
                  EncabezadoPlegable(
                    titulo: g.key,
                    abierto: _abiertas.contains(g.key),
                    alTocar: () => _alternar(g.key),
                    detalle: '(${g.value.length})',
                    tooltipAgregar: 'Nuevo producto en ${g.key}',
                    enlace: true,
                    alAgregar: () => _nuevoEn(g.value.first.tipoId, g.key),
                  ),
                  const Divider(height: 1),
                  if (_abiertas.contains(g.key))
                      for (final p in g.value)
                        ListTile(
                          dense: true,
                          title: Row(children: [
                            Flexible(child: Text(p.nombre)),
                            const SizedBox(width: 6),
                            IconoOrigen(p.origen),
                          ]),
                          subtitle: p.unidad.isEmpty ? null : Text(p.unidad),
                          onTap: () => _editar(p),
                          trailing: IconButton(
                            tooltip: 'Eliminar',
                            icon: const Icon(Icons.delete_outline, color: ColoresIcono.borrar),
                            onPressed: () => _eliminar(p),
                          ),
                        ),
                ],
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------ tipos y tiendas

/// Lista simple de nombres con alta, renombrar y eliminar (sirve para tipos y tiendas).
class _ListaNombres extends StatefulWidget {
  final String singular;
  final String nuevo; // «Nuevo tipo» / «Nueva tienda»
  final IconData icono;
  Color get colorIcono => icono == Icons.storefront_outlined ? ColoresIcono.tienda : ColoresIcono.categoria;
  final String heroTag;
  final Future<List<(int, String, String, String)>> Function() cargar;
  final Future<void> Function(String) crear;
  final Future<void> Function(int, String) renombrar;
  final Future<void> Function(int) eliminar;
  final String avisoEliminar;
  final AccionesLista acciones;
  /// «＋» de cada fila (por ejemplo, un producto nuevo en esa categoría). Devuelve si se agregó algo.
  final Future<bool> Function(int id, String nombre)? agregarEn;
  final String tooltipAgregarEn;

  const _ListaNombres({
    required this.acciones,
    this.agregarEn,
    this.tooltipAgregarEn = 'Agregar',
    required this.singular,
    required this.nuevo,
    required this.icono,
    required this.heroTag,
    required this.cargar,
    required this.crear,
    required this.renombrar,
    required this.eliminar,
    required this.avisoEliminar,
  });

  @override
  State<_ListaNombres> createState() => _ListaNombresState();
}

class _ListaNombresState extends State<_ListaNombres> {
  /// Filas: id, nombre, equipo de origen y cantidad (por ejemplo «3 producto(s)»), que va al medio de la fila.
  List<(int, String, String, String)>? _filas;
  /// Con el ojo: replegado muestra solo los nombres; desplegado, el detalle de cada fila.
  bool _detalles = false;

  @override
  void initState() {
    super.initState();
    widget.acciones
      ..agregar = _nuevo
      ..agrupada = true
      ..todoAbierto = _detalles
      ..alternarTodo = _alternarDetalles
      ..avisar();
    _cargar();
  }

  void _alternarDetalles() {
    setState(() => _detalles = !_detalles);
    widget.acciones
      ..todoAbierto = _detalles
      ..avisar();
  }

  Future<void> _cargar() async {
    final f = await widget.cargar();
    if (mounted) setState(() => _filas = f);
  }

  Future<void> _nuevo() async {
    final n = await pedirTexto(context, '${widget.nuevo} ${widget.singular}');
    if (n == null || !mounted) return;
    await intentar(context, () => widget.crear(n));
    await _cargar();
  }

  Future<void> _renombrar((int, String, String, String) f) async {
    final n = await pedirTexto(context, 'Renombrar ${widget.singular}', inicial: f.$2);
    if (n == null || !mounted) return;
    await intentar(context, () => widget.renombrar(f.$1, n));
    await _cargar();
  }

  Future<void> _eliminar((int, String, String, String) f) async {
    if (!await confirmar(context, 'Eliminar ${widget.singular}', '¿Eliminar «${f.$2}»? ${widget.avisoEliminar}')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () => widget.eliminar(f.$1));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final filas = _filas;
    if (filas == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: filas.isEmpty
          ? Vacio(icono: widget.icono, texto: 'No hay registros.')
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: filas.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final f = filas[i];
                final agregarEn = widget.agregarEn;
                return ListTile(
                  dense: true,
                  visualDensity: const VisualDensity(vertical: -4),
                  leading: _detalles
                      ? (widget.icono == Icons.storefront_outlined
                          ? const IconoTienda(tamano: 20)
                          : Icon(widget.icono, size: 20, color: widget.colorIcono))
                      : null,
                  // Nombre a la izquierda y la cantidad al medio (lejos de los botones de la derecha).
                  title: Row(children: [
                    Expanded(
                      flex: 3,
                      child: Row(children: [
                        Flexible(child: Text(f.$2, style: Theme.of(context).textTheme.bodyLarge)),
                        if (_detalles) ...[const SizedBox(width: 6), IconoOrigen(f.$3)],
                      ]),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(f.$4, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ]),
                  subtitle: _detalles && f.$3.isNotEmpty ? Text('Ingresado en ${nombreDeEquipo(f.$3)}') : null,
                  onTap: () => _renombrar(f),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Eliminar',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline, color: ColoresIcono.borrar),
                        onPressed: () => _eliminar(f),
                      ),
                      // El «＋» siempre al extremo derecho: todos en la misma columna.
                      if (agregarEn != null)
                        IconButton(
                          tooltip: '${widget.tooltipAgregarEn} ${f.$2}',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.add_circle_outline, color: ColoresIcono.agregar),
                          onPressed: () async {
                            if (await agregarEn(f.$1, f.$2)) await _cargar();
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _Tipos extends StatelessWidget {
  final AccionesLista acciones;
  const _Tipos({required this.acciones});
  @override
  Widget build(BuildContext context) => _ListaNombres(
        acciones: acciones,
        singular: 'categoría',
        nuevo: 'Nueva',
        icono: Icons.category_outlined,
        heroTag: 'fab-tipos',
        tooltipAgregarEn: 'Nuevo producto en',
        agregarEn: (id, _) async => await editarProducto(context, tipoInicial: id) != null,
        cargar: () async {
          final productos = await repo.productos();
          return [
            for (final t in await repo.tipos())
              (t.id, t.nombre, t.origen, '(${productos.where((p) => p.tipoId == t.id).length})'),
          ];
        },
        crear: (n) => repo.crearTipo(n),
        renombrar: repo.renombrarTipo,
        eliminar: repo.eliminarTipo,
        avisoEliminar: 'Solo se puede si no tiene productos.',
      );
}

class _Tiendas extends StatelessWidget {
  final AccionesLista acciones;
  const _Tiendas({required this.acciones});
  @override
  Widget build(BuildContext context) => _ListaNombres(
        acciones: acciones,
        singular: 'tienda',
        nuevo: 'Nueva',
        icono: Icons.storefront_outlined,
        heroTag: 'fab-tiendas',
        cargar: () async {
          // Contador: cuántos productos de los planes abiertos faltan comprar en esa tienda. El plan que se está
          // comprando cuenta por su compra abierta (sin lo ya comprado y con la tienda que tenga ahí).
          final porTienda = <int, int>{};
          void sumar(int? t) {
            if (t != null) porTienda[t] = (porTienda[t] ?? 0) + 1;
          }
          final abierta = await repo.compraAbierta();
          for (final p in await repo.planesActivos()) {
            if (abierta != null && abierta.planId == p.id) {
              for (final it in await repo.itemsCompra(abierta.id)) {
                if (it.planeado && !it.comprado) sumar(it.tiendaId);
              }
            } else {
              for (final it in await repo.itemsPlan(p.id)) {
                sumar(it.tiendaId);
              }
            }
          }
          return [
            for (final t in await repo.tiendas())
              (t.id, t.nombre, t.origen, '(${porTienda[t.id] ?? 0})'),
          ];
        },
        crear: (n) => repo.crearTienda(n),
        renombrar: repo.renombrarTienda,
        eliminar: repo.eliminarTienda,
        avisoEliminar: 'Los planes y compras que la usaban quedan sin tienda.',
      );
}

// ------------------------------------------------------------------ unidades

class _Unidades extends StatefulWidget {
  final AccionesLista acciones;
  const _Unidades({required this.acciones});
  @override
  State<_Unidades> createState() => _UnidadesState();
}

class _UnidadesState extends State<_Unidades> {
  List<Unidad>? _unidades;
  /// Cuántos productos usan cada abreviatura (en minúsculas).
  Map<String, int> _usos = {};
  /// Con el ojo: replegado muestra solo los nombres; desplegado, el detalle de cada fila.
  bool _detalles = false;

  void _alternarDetalles() {
    setState(() => _detalles = !_detalles);
    widget.acciones
      ..todoAbierto = _detalles
      ..avisar();
  }

  @override
  void initState() {
    super.initState();
    widget.acciones
      ..agregar = _editar
      ..agrupada = true
      ..todoAbierto = _detalles
      ..alternarTodo = _alternarDetalles
      ..avisar();
    _cargar();
  }

  Future<void> _cargar() async {
    final us = await repo.unidades();
    final usos = <String, int>{};
    for (final p in await repo.productos()) {
      final k = p.unidad.toLowerCase();
      usos[k] = (usos[k] ?? 0) + 1;
    }
    if (mounted) {
      setState(() {
        _unidades = us;
        _usos = usos;
      });
    }
  }

  Future<void> _editar([Unidad? u]) async {
    if (await editarUnidad(context, unidad: u) != null) await _cargar();
  }

  Future<void> _eliminar(Unidad u) async {
    if (!await confirmar(context, 'Eliminar unidad',
        '¿Eliminar ${u.nombre} (${u.abreviatura})? Solo se puede si ningún producto la usa.')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () => repo.eliminarUnidad(u.id));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final us = _unidades;
    if (us == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: us.isEmpty
          ? const Vacio(icono: Icons.straighten, texto: 'No hay unidades.')
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: us.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final u = us[i];
                return ListTile(
                  dense: true,
                  visualDensity: const VisualDensity(vertical: -4),
                  leading: _detalles
                      ? CircleAvatar(radius: 14, child: Text(u.abreviatura, style: const TextStyle(fontSize: 10)))
                      : null,
                  // Nombre a la izquierda y cuántos productos la usan al medio.
                  title: Row(children: [
                    Expanded(
                      flex: 3,
                      child: Row(children: [
                        Flexible(child: Text(u.nombre, style: Theme.of(context).textTheme.bodyLarge)),
                        if (_detalles) ...[const SizedBox(width: 6), IconoOrigen(u.origen)],
                      ]),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text('(${_usos[u.abreviatura.toLowerCase()] ?? 0})',
                          textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ]),
                  subtitle: _detalles ? Text(detalleConEquipo('Abreviatura: ${u.abreviatura}', u.origen)) : null,
                  onTap: () => _editar(u),
                  trailing: IconButton(
                    tooltip: 'Eliminar',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline, color: ColoresIcono.borrar),
                    onPressed: () => _eliminar(u),
                  ),
                );
              },
            ),
    );
  }
}

// ------------------------------------------------------------------ monedas

class _Monedas extends StatefulWidget {
  final AccionesLista acciones;
  const _Monedas({required this.acciones});
  @override
  State<_Monedas> createState() => _MonedasState();
}

class _MonedasState extends State<_Monedas> {
  List<Moneda>? _monedas;
  /// Con el ojo: replegado muestra solo los nombres; desplegado, el detalle de cada fila.
  bool _detalles = false;

  void _alternarDetalles() {
    setState(() => _detalles = !_detalles);
    widget.acciones
      ..todoAbierto = _detalles
      ..avisar();
  }

  @override
  void initState() {
    super.initState();
    widget.acciones
      ..agregar = _editar
      ..agrupada = true
      ..todoAbierto = _detalles
      ..alternarTodo = _alternarDetalles
      ..avisar();
    _cargar();
  }

  Future<void> _cargar() async {
    final ms = await repo.monedas();
    if (mounted) setState(() => _monedas = ms);
  }

  Future<void> _editar([Moneda? m]) async {
    final codigo = TextEditingController(text: m?.codigo ?? '');
    final nombre = TextEditingController(text: m?.nombre ?? '');
    final simbolo = TextEditingController(text: m?.simbolo ?? '');
    var predeterminada = m?.predeterminada ?? false;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setDlg) {
          Future<void> guardar() async {
            try {
              if (m == null) {
                await repo.crearMoneda(codigo.text, nombre.text, simbolo.text, predeterminada: predeterminada);
              } else {
                await repo.editarMoneda(m.id, codigo.text, nombre.text, simbolo.text, predeterminada: predeterminada);
              }
              if (d.mounted) Navigator.pop(d, true);
            } catch (e) {
              setDlg(() => error = e.toString());
            }
          }

          return AlertDialog(
            title: Text(m == null ? 'Nueva moneda' : 'Editar moneda'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nombre,
                    autofocus: m == null,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Sol, Dólar…'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codigo,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Código', hintText: 'PEN'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: simbolo,
                          decoration: const InputDecoration(labelText: 'Símbolo', hintText: 'S/'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Predeterminada para compras nuevas'),
                    value: predeterminada,
                    // La predeterminada no se puede desmarcar: se elige otra en su lugar.
                    onChanged: (m?.predeterminada ?? false) ? null : (v) => setDlg(() => predeterminada = v ?? false),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(error!, style: TextStyle(color: Theme.of(d).colorScheme.error)),
                    ),
                ],
              ),
            ),
            actions: [
              BotonCancelar(alTocar: () => Navigator.pop(d, false)),
              BotonGuardar(alTocar: guardar),
            ],
          );
        },
      ),
    );
    if (ok == true) await _cargar();
  }

  Future<void> _predeterminada(Moneda m) async {
    await repo.marcarPredeterminada(m.id);
    await _cargar();
  }

  Future<void> _eliminar(Moneda m) async {
    if (!await confirmar(context, 'Eliminar moneda', '¿Eliminar ${m.nombre} (${m.codigo})?')) return;
    if (!mounted) return;
    await intentar(context, () => repo.eliminarMoneda(m.id));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final ms = _monedas;
    if (ms == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: ms.isEmpty
          ? const Vacio(icono: Icons.payments_outlined, texto: 'No hay monedas.')
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: ms.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final m = ms[i];
                return ListTile(
                  dense: true,
                  visualDensity: const VisualDensity(vertical: -4),
                  leading: _detalles
                      ? CircleAvatar(radius: 14, child: Text(m.simbolo, style: const TextStyle(fontSize: 11)))
                      : null,
                  title: Row(children: [
                    Flexible(child: Text(m.nombre, style: Theme.of(context).textTheme.bodyLarge)),
                    if (_detalles) ...[const SizedBox(width: 6), IconoOrigen(m.origen)],
                  ]),
                  subtitle: _detalles
                      ? Text(detalleConEquipo(
                          'Código: ${m.codigo} · símbolo ${m.simbolo}${m.predeterminada ? ' · predeterminada' : ''}', m.origen))
                      : null,
                  onTap: () => _editar(m),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: m.predeterminada ? 'Predeterminada' : 'Usar como predeterminada',
                        icon: Icon(m.predeterminada ? Icons.star : Icons.star_border, color: ColoresIcono.estrella),
                        onPressed: m.predeterminada ? null : () => _predeterminada(m),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Eliminar',
                        icon: const Icon(Icons.delete_outline, color: ColoresIcono.borrar),
                        onPressed: () => _eliminar(m),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
