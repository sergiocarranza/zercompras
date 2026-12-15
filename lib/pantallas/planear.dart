// Opción «Planear»: planes de compra activos (puede haber varios) y su detalle.

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../util/formato.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'logo.dart';
import 'renglon_plan.dart';
import 'selector_productos.dart';

class PantallaPlanear extends StatefulWidget {
  const PantallaPlanear({super.key});

  @override
  State<PantallaPlanear> createState() => _PantallaPlanearState();
}

class _PantallaPlanearState extends State<PantallaPlanear> {
  List<Plan>? _planes;
  /// v1.27.0: planes desplegados (tocar la fila) y sus productos ya leídos.
  final Set<int> _abiertos = {};
  final Map<int, List<Item>> _itemsDe = {};

  Future<void> _alternar(Plan p) async {
    if (_abiertos.remove(p.id)) {
      setState(() {});
      return;
    }
    final items = _itemsDe[p.id] ?? await repo.itemsPlan(p.id);
    if (!mounted) return;
    setState(() {
      _itemsDe[p.id] = items;
      _abiertos.add(p.id);
    });
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final ps = await repo.planesActivos();
    _itemsDe.clear();
    for (final id in _abiertos) {
      _itemsDe[id] = await repo.itemsPlan(id);
    }
    if (mounted) setState(() => _planes = ps);
  }

  Future<void> _nuevo() async {
    final nombre = await pedirTexto(context, 'Nuevo plan de compra',
        inicial: 'Plan del ${fecha(DateTime.now())}');
    if (nombre == null || !mounted) return;
    late int id;
    final ok = await intentar(context, () async => id = await repo.crearPlan(nombre));
    if (!ok || !mounted) return;
    await _abrir(id);
  }

  Future<void> _abrir(int id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => DetallePlan(planId: id)));
    await _cargar();
  }

  Future<void> _renombrar(Plan p) async {
    final n = await pedirTexto(context, 'Renombrar plan', inicial: p.nombre);
    if (n == null || !mounted) return;
    await intentar(context, () => repo.renombrarPlan(p.id, n));
    await _cargar();
  }

  Future<void> _eliminar(Plan p) async {
    if (!await confirmar(context, 'Eliminar plan', '¿Eliminar «${p.nombre}» y sus ${p.cantidadItems} producto(s)?')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () => repo.eliminarPlan(p.id));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final planes = _planes;
    return Scaffold(
      appBar: AppBar(title: const TituloApp(), actions: const [BotonSincronizar()]),
      body: planes == null
          ? const Center(child: CircularProgressIndicator())
          : planes.isEmpty
              ? Vacio(
                  icono: Icons.edit_note,
                  texto: 'No hay planes de compra activos.\nCreá uno con ＋ y elegí qué hay que comprar.',
                  accion: BotonMas(tooltip: 'Nuevo plan', alTocar: _nuevo),
                )
              : RefreshIndicator(
                  onRefresh: _cargar,
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: planes.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final p = planes[i];
                      final abierto = _abiertos.contains(p.id);
                      final items = _itemsDe[p.id];
                      // v1.27.0: tocar la fila despliega sus productos (por tienda, numerados); «Editar plan» lo abre.
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                            leading: CircleAvatar(child: Text('${p.cantidadItems}')),
                            title: Row(children: [
                              Flexible(child: Text(p.nombre)),
                              const SizedBox(width: 6),
                              IconoOrigen(p.origen),
                            ]),
                            subtitle: Text('Creado: ${fecha(p.creado)} · ${p.cantidadItems} producto(s)'),
                            onTap: () => _alternar(p),
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) => switch (v) {
                                'editar' => _abrir(p.id),
                                'renombrar' => _renombrar(p),
                                _ => _eliminar(p),
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'editar', child: Text('Editar plan')),
                                PopupMenuItem(value: 'renombrar', child: Text('Renombrar')),
                                PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
                              ],
                            ),
                          ),
                          if (abierto && items != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (items.isEmpty)
                                    Text('El plan está vacío.', style: Theme.of(context).textTheme.bodySmall)
                                  else
                                    ProductosPorTienda(items: items),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FilledButton.tonalIcon(
                                      onPressed: () => _abrir(p.id),
                                      icon: const Icon(Icons.edit_note, color: ColoresIcono.planear),
                                      label: const Text('Editar plan'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
      floatingActionButton: FlotanteMas(tooltip: 'Nuevo plan', alTocar: _nuevo),
    );
  }
}

/// Detalle de un plan: 🗑️ nombre, cantidad y tienda por producto.
class DetallePlan extends StatefulWidget {
  final int planId;
  const DetallePlan({super.key, required this.planId});

  @override
  State<DetallePlan> createState() => _DetallePlanState();
}

class _DetallePlanState extends State<DetallePlan> {
  Plan? _plan;
  List<Item> _items = [];
  /// Tiendas abiertas en la lista (0 = «Sin tienda»). Empiezan todas plegadas.
  final Set<int> _tiendasAbiertas = {};
  List<Tienda> _tiendas = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final plan = await repo.plan(widget.planId);
    final items = await repo.itemsPlan(widget.planId);
    final tiendas = await repo.tiendas();
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _items = items;
      _tiendas = tiendas;
      _cargando = false;
    });
  }

  /// Ventana: categoría → producto → tienda → cantidad (y descripción).
  /// [tiendaId]: tienda ya elegida (el «＋» de cada tienda).
  Future<void> _agregar([int? tiendaId]) async {
    final r = await pedirRenglonPlan(context,
        excluir: _items.map((i) => i.productoId).toSet(), tiendaInicial: tiendaId);
    if (r == null || !mounted) return;
    await intentar(context, () => agregarRenglonesAPlan(widget.planId, [r]));
    _tiendasAbiertas
      ..clear()
      ..add(r.tiendaId ?? 0); // que se vea dónde quedó (las demás se repliegan)
    await _cargar();
  }

  /// Lista grande del maestro: al marcar cada producto se abre la misma ventana (tienda, cantidad, descripción).
  Future<void> _agregarDeLista() async {
    final detalles = <int, RenglonPlan>{};
    final ids = await SelectorProductos.abrir(context,
        titulo: 'Agregar al plan', yaIncluidos: _items.map((i) => i.productoId).toSet(), detalles: detalles);
    if (ids == null || ids.isEmpty || !mounted) return;
    final renglones = [
      for (final id in ids) detalles[id] ?? (productoId: id, tiendaId: null, cantidad: 1.0, descripcion: ''),
    ];
    await intentar(context, () => agregarRenglonesAPlan(widget.planId, renglones));
    _tiendasAbiertas
      ..clear()
      ..addAll([for (final r in renglones) r.tiendaId ?? 0]);
    await _cargar();
  }

  Future<void> _descripcion(Item it) async {
    final d = await pedirTexto(context, it.producto,
        inicial: it.descripcion, etiqueta: 'Descripción (marca, tamaño, detalle…)');
    if (d == null || d.trim() == it.descripcion) return;
    await repo.cambiarDescripcionPlan(it.id, d);
    await _cargar();
  }

  Future<void> _quitar(Item it) async {
    await repo.quitarDePlan(it.id);
    await _cargar();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Se quitó «${it.producto}»'),
        // Con un botón de acción, Flutter deja el aviso fijo hasta que se lo toque; acá se va solo a los 5 segundos.
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            await repo.agregarAPlan(widget.planId, [it.productoId], tiendaId: it.tiendaId);
            final nuevos = await repo.itemsPlan(widget.planId);
            for (final n in nuevos) {
              if (n.productoId != it.productoId) continue;
              if (it.cantidad != 1) await repo.cambiarCantidadPlan(n.id, it.cantidad);
              if (it.descripcion.isNotEmpty) await repo.cambiarDescripcionPlan(n.id, it.descripcion);
            }
            await _cargar();
          },
        ),
      ));
  }

  Future<void> _cantidad(Item it, double v) async {
    if (!await intentar(context, () => repo.cambiarCantidadPlan(it.id, v))) return;
    await _cargar();
  }

  Future<void> _tienda(Item it, int? tiendaId) async {
    // Se queda en la tienda en la que se estaba trabajando (el contador de la otra tienda sube).
    await repo.cambiarTiendaPlan(it.id, tiendaId);
    await _cargar();
  }

  Future<void> _tiendaParaTodos(int elegida) async {
    _tiendasAbiertas
      ..clear()
      ..add(elegida);
    for (final it in _items) {
      await repo.cambiarTiendaPlan(it.id, elegida == 0 ? null : elegida);
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    _numero = numerarPorTienda(_items);
    return Scaffold(
      appBar: AppBar(
        title: Text(_plan?.nombre ?? 'Plan'),
        actions: [
          if (_items.isNotEmpty)
            () {
              final ids = [for (final g in agruparPorTienda(_items)) g.id];
              return BotonOjo(
                todoAbierto: ids.every(_tiendasAbiertas.contains),
                alTocar: () => setState(() => alternarTodos(_tiendasAbiertas, ids)),
              );
            }(),
          // ＋ arriba (no flotante abajo, que tapaba la lista larga)
          if (_items.isNotEmpty)
            IconButton(
              tooltip: 'Agregar producto',
              icon: const Icon(Icons.add_circle_outline, color: ColoresIcono.agregar),
              onPressed: () => _agregar(),
            ),
          IconButton(
            tooltip: 'Agregar desde la lista de productos',
            icon: const Icon(Icons.playlist_add, color: ColoresIcono.agregar),
            onPressed: _agregarDeLista,
          ),
          if (_items.isNotEmpty && _tiendas.isNotEmpty)
            MenuConLetras<int>(
              opciones: [const OpcionMenu(0, 'Sin tienda'), for (final t in _tiendas) OpcionMenu(t.id, t.nombre)],
              seleccionado: null,
              alElegir: _tiendaParaTodos,
              boton: (context, abrirCerrar) => IconButton(
                tooltip: 'Tienda para todos',
                icon: const IconoTienda(tamano: 24),
                onPressed: abrirCerrar,
              ),
            ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Vacio(
                  icono: Icons.playlist_add,
                  texto: 'El plan está vacío.\nAgregá un producto con ＋ (o varios desde la lista, arriba).',
                  accion: BotonMas(tooltip: 'Agregar producto', alTocar: _agregar),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (final g in agruparPorTienda(_items)) ...[
                      EncabezadoPlegable(
                        titulo: g.nombre,
                        abierto: _tiendasAbiertas.contains(g.id),
                        alTocar: () => setState(() {
                          // Acordeón: abrir una tienda repliega las demás.
                          if (!_tiendasAbiertas.remove(g.id)) {
                            _tiendasAbiertas
                              ..clear()
                              ..add(g.id);
                          }
                        }),
                        detalle: '${g.items.length} producto(s)',
                        tooltipAgregar: 'Agregar producto en ${g.nombre}',
                        alAgregar: () => _agregar(g.id == 0 ? null : g.id),
                      ),
                      const Divider(height: 1),
                      if (_tiendasAbiertas.contains(g.id))
                        for (final it in g.items) ...[_fila(it), const Divider(height: 1)],
                    ],
                  ],
                ),
    );
  }

  /// Número consecutivo de cada producto del plan (v1.25.0).
  Map<int, int> _numero = {};

  Widget _fila(Item it) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Quitar del plan',
                            icon: Icon(Icons.delete_outline, color: ColoresIcono.borrar),
                            onPressed: () => _quitar(it),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  NumeroFila(_numero[it.id]),
                                  const SizedBox(width: 6),
                                  Flexible(child: Text(it.producto, style: Theme.of(context).textTheme.titleMedium)),
                                  const SizedBox(width: 6),
                                  IconoOrigen(it.origen),
                                ]),
                                TextoDescripcion(it.descripcion, alTocar: () => _descripcion(it)),
                              ],
                            ),
                          ),
                          BotonMoverTienda(tiendas: _tiendas, tiendaId: it.tiendaId, alCambiar: (t) => _tienda(it, t)),
                          ControlCantidad(valor: it.cantidad, unidad: it.unidad, alCambiar: (v) => _cantidad(it, v)),
                        ],
                      ),
                    );
  }
}
