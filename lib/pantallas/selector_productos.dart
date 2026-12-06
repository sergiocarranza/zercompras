// Elegir varios productos del maestro, agrupados por categoría (plegadas: se abren con un toque), con búsqueda.
// Devuelve el conjunto de ids elegidos (o null si se cancela). Con [detalles] (al planear), al marcar un producto se
// abre la ventana de tienda, cantidad y descripción, y lo pedido queda en ese mapa.

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../util/formato.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'maestros.dart' show editarProducto;
import 'renglon_plan.dart';

class SelectorProductos extends StatefulWidget {
  final String titulo;
  /// Productos que ya están en la lista: se muestran marcados y deshabilitados.
  final Set<int> yaIncluidos;
  /// Si no es null, al marcar un producto se piden tienda, cantidad y descripción, y se guardan acá.
  final Map<int, RenglonPlan>? detalles;
  const SelectorProductos({super.key, required this.titulo, this.yaIncluidos = const {}, this.detalles});

  static Future<Set<int>?> abrir(BuildContext context,
          {required String titulo, Set<int> yaIncluidos = const {}, Map<int, RenglonPlan>? detalles}) =>
      Navigator.push<Set<int>>(
        context,
        MaterialPageRoute(
            builder: (_) => SelectorProductos(titulo: titulo, yaIncluidos: yaIncluidos, detalles: detalles)),
      );

  @override
  State<SelectorProductos> createState() => _SelectorProductosState();
}

class _SelectorProductosState extends State<SelectorProductos> {
  List<Producto> _productos = [];
  final Set<int> _elegidos = {};
  /// Categorías abiertas (al buscar se abren todas las que tienen resultados).
  final Set<String> _abiertas = {};
  String _busqueda = '';
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final ps = await repo.productos();
    if (!mounted) return;
    setState(() {
      _productos = ps;
      _cargando = false;
    });
  }

  /// [tipoId]: categoría ya elegida (el «＋» de cada categoría).
  Future<void> _nuevoProducto([int? tipoId]) async {
    final id = await editarProducto(context, nombreInicial: _busqueda, tipoInicial: tipoId);
    if (id != null) {
      await _cargar();
      if (!mounted) return;
      final p = _productos.where((x) => x.id == id).firstOrNull;
      if (p == null) return;
      setState(() => _abiertas.add(p.tipoNombre));
      await _marcar(p, true);
    }
  }

  /// Marca o desmarca un producto. Al planear, marcarlo abre la ventana de tienda, cantidad y descripción.
  Future<void> _marcar(Producto p, bool marcar) async {
    final detalles = widget.detalles;
    if (!marcar) {
      setState(() {
        _elegidos.remove(p.id);
        detalles?.remove(p.id);
      });
      return;
    }
    if (detalles != null) {
      final r = await pedirRenglonPlan(context, producto: p, inicial: detalles[p.id]);
      if (r == null || !mounted) return;
      detalles[p.id] = r;
    }
    setState(() => _elegidos.add(p.id));
  }

  /// «2 Kg · Marca X»: lo pedido al marcar.
  String? _resumen(Producto p) {
    final r = widget.detalles?[p.id];
    if (r == null) return null;
    return [
      cantidadConUnidad(r.cantidad, p.unidad),
      if (r.descripcion.isNotEmpty) r.descripcion,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final filtro = sinAcentos(_busqueda.trim());
    final visibles = filtro.isEmpty
        ? _productos
        : _productos.where((p) => sinAcentos(p.nombre).contains(filtro) || sinAcentos(p.tipoNombre).contains(filtro)).toList();
    final grupos = <String, List<Producto>>{};
    for (final p in visibles) {
      grupos.putIfAbsent(p.tipoNombre, () => []).add(p);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titulo),
        actions: [
          IconButton(tooltip: 'Nuevo producto', icon: const Icon(Icons.add, color: ColoresIcono.agregar), onPressed: _nuevoProducto),
          if (filtro.isEmpty && grupos.isNotEmpty)
            BotonOjo(
              todoAbierto: grupos.keys.every(_abiertas.contains),
              alTocar: () => setState(() => alternarTodos(_abiertas, grupos.keys)),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, color: ColoresIcono.ver),
                hintText: 'Buscar producto o categoría',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _busqueda = v),
            ),
          ),
        ),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : visibles.isEmpty
              ? Vacio(
                  icono: Icons.search_off,
                  texto: 'No hay productos que coincidan.',
                  accion: BotonMas(
                    tooltip: _busqueda.trim().isEmpty ? 'Nuevo producto' : 'Crear «${_busqueda.trim()}»',
                    alTocar: _nuevoProducto,
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final g in grupos.entries) ...[
                      EncabezadoPlegable(
                        titulo: g.key,
                        abierto: filtro.isNotEmpty || _abiertas.contains(g.key),
                        alTocar: () => setState(() {
                          if (!_abiertas.remove(g.key)) _abiertas.add(g.key);
                        }),
                        detalle: () {
                          final n = g.value.where((p) => _elegidos.contains(p.id)).length;
                          return n == 0 ? '${g.value.length}' : '$n de ${g.value.length} elegidos';
                        }(),
                        tooltipAgregar: 'Nuevo producto en ${g.key}',
                        alAgregar: () => _nuevoProducto(g.value.first.tipoId),
                      ),
                      const Divider(height: 1),
                      if (filtro.isNotEmpty || _abiertas.contains(g.key))
                        for (final p in g.value)
                        CheckboxListTile(
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Row(children: [
                            Flexible(child: Text(p.nombre)),
                            const SizedBox(width: 6),
                            IconoOrigen(p.origen),
                          ]),
                          subtitle: widget.yaIncluidos.contains(p.id)
                              ? const Text('Ya está en la lista')
                              : (_resumen(p) == null ? null : Text(_resumen(p)!)),
                          secondary: p.unidad.isEmpty ? null : Text(p.unidad),
                          value: widget.yaIncluidos.contains(p.id) || _elegidos.contains(p.id),
                          onChanged: widget.yaIncluidos.contains(p.id)
                              ? null
                              : (v) => _marcar(p, v == true),
                        ),
                    ],
                  ],
                ),
      floatingActionButton: _elegidos.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, Set<int>.from(_elegidos)),
              tooltip: 'Listo',
              icon: const Icon(Icons.check, color: ColoresIcono.agregar),
              label: Text('${_elegidos.length}'),
            ),
    );
  }
}
