// Opción «Comprar»: elegir un plan (o ninguno), registrar la fecha, marcar lo comprado con los
// en cada producto Cancelar (X roja, izquierda) y Salvar (ícono azul de guardar, derecha), anotar precios y «Cerrar compra».

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../util/formato.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'logo.dart';
import 'historial.dart' show DetalleCompra;
import 'selector_productos.dart';

class PantallaComprar extends StatefulWidget {
  final VoidCallback irAPlanear;
  const PantallaComprar({super.key, required this.irAPlanear});

  @override
  State<PantallaComprar> createState() => _PantallaComprarState();
}

class _PantallaComprarState extends State<PantallaComprar> {
  bool _cargando = true;
  Compra? _compra;
  List<Item> _items = [];
  List<Tienda> _tiendas = [];
  List<Plan> _planes = [];
  List<Moneda> _monedas = [];
  double _total = 0;
  /// Tiendas abiertas en la lista (0 = «Sin tienda»). Empiezan todas plegadas.
  final Set<int> _tiendasAbiertas = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final compra = await repo.compraAbierta();
    final tiendas = await repo.tiendas();
    final items = compra == null ? <Item>[] : await repo.itemsCompra(compra.id);
    final planes = await repo.planesActivos();
    final total = compra == null ? 0.0 : await repo.totalMarcado(compra.id);
    final monedas = await repo.monedas();
    if (!mounted) return;
    setState(() {
      _compra = compra;
      _items = items;
      _tiendas = tiendas;
      _planes = planes;
      _total = total;
      _monedas = monedas;
      _cargando = false;
    });
  }

  // ------------------------------------------------------------ empezar

  Future<void> _empezar(int? planId) async {
    await intentar(context, () => repo.iniciarCompra(planId: planId));
    await _cargar();
  }

  /// Cambia el plan que se está comprando: descarta la compra abierta (el plan anterior queda como estaba) y
  /// empieza la del plan elegido, con la misma fecha y moneda. 0 = comprar sin plan.
  Future<void> _cambiarPlan(int elegido) async {
    final c = _compra;
    if (c == null) return;
    final nuevo = elegido == 0 ? null : elegido;
    if (nuevo == c.planId) return;
    final nombre = nuevo == null ? 'una compra sin plan' : '«${_planes.firstWhere((p) => p.id == nuevo).nombre}»';
    final marcados = _items.where((i) => i.comprado || i.precio != null).length;
    if (marcados > 0 &&
        !await confirmar(context, 'Cambiar de plan',
            'En esta compra hay $marcados producto(s) marcados o con precio; se descartan. '
            'Se empieza $nombre con la misma fecha y moneda. El plan anterior queda como estaba.',
            si: 'Cambiar', no: 'Volver')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () async {
      await repo.cancelarCompra(c.id);
      await repo.iniciarCompra(planId: nuevo, fechaCompra: c.fecha, monedaId: c.monedaId);
    });
    _tiendasAbiertas.clear();
    await _cargar();
  }

  Widget _elegirPlan() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('¿Qué plan vas a comprar?', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('Se registra la fecha de hoy y podrás agregar productos que no estaban planeados.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        if (_planes.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: ColoresIcono.info),
              title: const Text('No hay planes activos'),
              subtitle: const Text('Podés crear uno en «Planear» o comprar sin plan.'),
              trailing: TextButton(onPressed: widget.irAPlanear, child: const Text('Planear')),
            ),
          ),
        for (final p in _planes)
          Card(
            child: ListTile(
              leading: const Icon(Icons.checklist, color: ColoresIcono.agregar),
              title: Text(p.nombre),
              subtitle: Text('${p.cantidadItems} producto(s) · creado ${fecha(p.creado)}'),
              trailing: const Icon(Icons.chevron_right, color: ColoresIcono.info),
              onTap: () => _empezar(p.id),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _empezar(null),
          icon: const Icon(Icons.add_shopping_cart, color: ColoresIcono.agregar),
          label: const Text('Comprar sin plan'),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ compra abierta

  Future<void> _marcar(Item it, bool valor) async {
    // Respuesta inmediata en pantalla; después se graba.
    setState(() {
      final i = _items.indexWhere((x) => x.id == it.id);
      if (i >= 0) {
        _items[i] = Item(
          id: it.id,
          productoId: it.productoId,
          producto: it.producto,
          tipo: it.tipo,
          unidad: it.unidad,
          cantidad: it.cantidad,
          tiendaId: it.tiendaId,
          tienda: it.tienda,
          precio: it.precio,
          comprado: valor,
          planeado: it.planeado,
          descripcion: it.descripcion,
          origen: it.origen,
        );
      }
    });
    await repo.marcarComprado(it.id, valor);
    await _cargar();
  }

  Future<void> _precio(Item it, double? v) async {
    if (!await intentar(context, () => repo.cambiarPrecio(it.id, v))) return;
    await _cargar();
  }

  Future<void> _cantidad(Item it, double? v) async {
    if (v == null || v <= 0) {
      avisar(context, 'La cantidad debe ser mayor que cero.');
      await _cargar();
      return;
    }
    if (!await intentar(context, () => repo.cambiarCantidadCompra(it.id, v))) return;
    await _cargar();
  }

  Future<void> _moneda(int monedaId) async {
    final c = _compra;
    if (c == null) return;
    await repo.cambiarMonedaCompra(c.id, monedaId);
    await _cargar();
  }

  Future<void> _tienda(Item it, int? t) async {
    _tiendasAbiertas.add(t ?? 0); // que se vea a dónde pasó
    await repo.cambiarTiendaCompra(it.id, t);
    await _cargar();
  }

  Future<void> _quitar(Item it) async {
    // Se saca de la lista enseguida (lo exige Dismissible) y después se borra de la base.
    setState(() => _items.removeWhere((x) => x.id == it.id));
    await repo.quitarDeCompra(it.id);
    await _cargar();
    if (mounted) avisar(context, 'Se quitó «${it.producto}» de esta compra');
  }

  /// [tiendaId]: tienda en la que quedan los productos agregados (el «＋» de cada tienda).
  Future<void> _agregarNoPlaneados([int? tiendaId]) async {
    final c = _compra;
    if (c == null) return;
    final ids = await SelectorProductos.abrir(context,
        titulo: 'Agregar a la compra', yaIncluidos: _items.map((i) => i.productoId).toSet());
    if (ids == null || ids.isEmpty || !mounted) return;
    await intentar(context, () async {
      await repo.agregarACompra(c.id, ids);
      if (tiendaId == null) return;
      for (final it in await repo.itemsCompra(c.id)) {
        if (ids.contains(it.productoId) && it.tiendaId == null) await repo.cambiarTiendaCompra(it.id, tiendaId);
      }
    });
    _tiendasAbiertas.add(tiendaId ?? 0);
    await _cargar();
  }

  Future<void> _cambiarFecha() async {
    final c = _compra;
    if (c == null) return;
    final f = await showDatePicker(
      context: context,
      initialDate: c.fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Fecha de la compra',
    );
    if (f == null) return;
    await repo.cambiarFechaCompra(c.id, f);
    await _cargar();
  }

  Future<void> _cancelar() async {
    final c = _compra;
    if (c == null) return;
    if (!await confirmar(context, 'Cancelar compra',
        'Se descarta ${numeroCompra(c.numero)} con todo lo marcado. El plan queda como estaba.',
        si: 'Descartar', no: 'Volver')) {
      return;
    }
    await repo.cancelarCompra(c.id);
    await _cargar();
  }

  Future<void> _cerrar() async {
    final c = _compra;
    if (c == null) return;
    final faltan = await repo.pendientes(c.id);
    final total = await repo.totalMarcado(c.id);
    if (!mounted) return;

    bool aPlanNuevo = false;
    if (faltan > 0) {
      final r = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Cerrar compra'),
          content: Text('Hay $faltan producto(s) que no se compraron.\n\n'
              '¿Querés agregarlos a un Plan de Compra Nuevo?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, 'cancelar'), child: const Text('Volver')),
            TextButton(onPressed: () => Navigator.pop(d, 'no'), child: const Text('No')),
            FilledButton(onPressed: () => Navigator.pop(d, 'si'), child: const Text('Sí, agregar')),
          ],
        ),
      );
      if (r == null || r == 'cancelar') return;
      aPlanNuevo = r == 'si';
    } else {
      if (!await confirmar(context, 'Cerrar compra',
          'Total gastado: ${montoConMoneda(total, c.monedaSimbolo)}\n¿Cerrar ${numeroCompra(c.numero)}?',
          si: 'Cerrar compra', no: 'Volver')) {
        return;
      }
    }
    if (!mounted) return;

    late CierreCompra cierre;
    final ok = await intentar(context, () async {
      cierre = await repo.cerrarCompra(c.id, pendientesAPlanNuevo: aPlanNuevo);
    });
    if (!ok || !mounted) return;
    final cerrada = await repo.compra(cierre.compraId);
    await _cargar();
    if (!mounted || cerrada == null) return;
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline, size: 40, color: ColoresIcono.agregar),
        title: Text(numeroCompra(cerrada.numero)),
        content: Text('Cerrada: ${fecha(cerrada.cerrada ?? DateTime.now())}\n'
            'Total gastado: ${montoConMoneda(cerrada.total, cerrada.monedaSimbolo)}'
            '${cierre.planNuevoId != null ? '\n\nLos productos no comprados quedaron en el plan «Pendientes de ${numeroCompra(cerrada.numero)}».' : ''}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(d);
              Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleCompra(compraId: cerrada.id)));
            },
            child: const Text('Ver detalle'),
          ),
          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Listo')),
        ],
      ),
    );
  }

  Widget _fila(Item it, String simbolo) {
    final tema = Theme.of(context);
    // Cancelar (X roja, a la izquierda): no se compra / deshace lo confirmado. Se ve apagada si no hay nada
    // que deshacer. Salvar (ícono azul de guardar, a la derecha): confirma que se compró; confirmado, queda resaltado.
    final cancelar = IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: 'Cancelar: no se compra',
      onPressed: it.comprado ? () => _marcar(it, false) : null,
      icon: Opacity(opacity: it.comprado ? 1 : 0.35, child: const IconoCancelar()),
    );
    final salvar = IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: it.comprado ? 'Comprado' : 'Salvar: comprado',
      isSelected: it.comprado,
      style: IconButton.styleFrom(
        backgroundColor: it.comprado ? const Color(0xFF2979FF).withValues(alpha: 0.18) : null,
      ),
      onPressed: () => _marcar(it, true),
      icon: const IconoGuardar(),
    );
    return Dismissible(
      key: ValueKey('ci-${it.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: tema.colorScheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline, color: tema.colorScheme.onErrorContainer),
      ),
      confirmDismiss: (_) => confirmar(context, 'Quitar producto', '¿Quitar «${it.producto}» de esta compra?'),
      onDismissed: (_) => _quitar(it),
      child: Container(
        color: it.comprado ? tema.colorScheme.primaryContainer.withValues(alpha: 0.35) : null,
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            cancelar,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nombre (tocarlo también marca/desmarca) + botón para pasarlo a otra tienda
                  InkWell(
                    onTap: () => _marcar(it, !it.comprado),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 2),
                      child: Row(
                        children: [
                          NumeroFila(_numero[it.id]),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              it.producto,
                              style: tema.textTheme.titleMedium?.copyWith(
                                decoration: it.comprado ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          Padding(padding: const EdgeInsets.only(left: 6), child: IconoOrigen(it.origen)),
                          if (!it.planeado)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Text('no planeado',
                                  style: tema.textTheme.labelSmall?.copyWith(color: tema.colorScheme.tertiary)),
                            ),
                          BotonMoverTienda(tiendas: _tiendas, tiendaId: it.tiendaId, alCambiar: (t) => _tienda(it, t)),
                        ],
                      ),
                    ),
                  ),
                  if (it.descripcion.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(bottom: 2), child: TextoDescripcion(it.descripcion)),
                  const SizedBox(height: 2),
                  // Cantidad y Precio, con su rótulo completo
                  Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: CampoNumero(
                          key: ValueKey('cant-${it.id}'),
                          etiqueta: 'Cantidad',
                          sufijo: it.unidad.isEmpty ? null : it.unidad,
                          valor: it.cantidad,
                          decimales: false,
                          permitirVacio: false,
                          alCambiar: (v) => _cantidad(it, v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: CampoNumero(
                          key: ValueKey('precio-${it.id}'),
                          etiqueta: 'Precio',
                          prefijo: simbolo,
                          valor: it.precio,
                          alCambiar: (v) => _precio(it, v),
                        ),
                      ),
                      // Resuelto (marcado) / pendiente: el mismo estado que Salvar y Cancelar.
                      Tooltip(
                        message: it.comprado ? 'Resuelto' : 'Pendiente',
                        child: Checkbox(
                          visualDensity: VisualDensity.compact,
                          value: it.comprado,
                          onChanged: (v) => _marcar(it, v ?? false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            salvar,
          ],
        ),
      ),
    );
  }

  /// Los productos agrupados por tienda (en orden alfabético; «Sin tienda» al final). Cada tienda se abre y
  /// se cierra con un toque.
  /// Número consecutivo de cada producto de la compra (v1.25.0).
  Map<int, int> _numero = {};

  Widget _listaPorTienda(String simbolo) {
    final tema = Theme.of(context);
    _numero = numerarPorTienda(_items);
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final g in agruparPorTienda(_items)) ...() {
          final k = g.id;
          final lista = g.items;
          final hechos = lista.where((i) => i.comprado).length;
          // Subtotal de la tienda: lo ya comprado ahí (misma regla que el Total de abajo).
          final subtotal = lista.where((i) => i.comprado).fold<double>(0, (s, i) => s + (i.precio ?? 0));
          final abierta = _tiendasAbiertas.contains(k);
          return [
            EncabezadoPlegable(
              titulo: g.nombre,
              abierto: abierta,
              alTocar: () => setState(() {
                if (!_tiendasAbiertas.remove(k)) _tiendasAbiertas.add(k);
              }),
              detalle: '$hechos de ${lista.length} · ${montoConMoneda(subtotal, simbolo)}',
              tooltipAgregar: 'Agregar producto en ${g.nombre}',
              alAgregar: () => _agregarNoPlaneados(k == 0 ? null : k),
              extra: hechos == lista.length
                  ? Icon(Icons.check_circle, size: 18, color: tema.colorScheme.primary)
                  : null,
            ),
            const Divider(height: 1),
            if (abierta)
              for (final it in lista) ...[_fila(it, simbolo), const Divider(height: 1)],
          ];
        }(),
      ],
    );
  }

  Widget _compraAbierta(Compra c) {
    final comprados = _items.where((i) => i.comprado).length;
    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: ListTile(
            leading: const Icon(Icons.event, color: ColoresIcono.fecha),
            title: Row(children: [
              Flexible(child: Text('${numeroCompra(c.numero)} · ${fecha(c.fecha)}')),
              const SizedBox(width: 6),
              IconoOrigen(c.origen),
            ]),
            // El plan que se está comprando: tocarlo permite elegir otro de los planes activos.
            subtitle: Align(
              alignment: Alignment.centerLeft,
              child: MenuConLetras<int>(
                opciones: [const OpcionMenu(0, 'Sin plan'), for (final p in _planes) OpcionMenu(p.id, p.nombre)],
                seleccionado: c.planId ?? 0,
                alElegir: _cambiarPlan,
                boton: (context, abrirCerrar) => InkWell(
                  onTap: abrirCerrar,
                  borderRadius: BorderRadius.circular(4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(c.planNombre == null ? 'Sin plan' : 'Plan: ${c.planNombre}'),
                    const Icon(Icons.arrow_drop_down, size: 20, color: ColoresIcono.info),
                  ]),
                ),
              ),
            ),
            onTap: _cambiarFecha,
            trailing: MenuConLetras<int>(
              opciones: [for (final m in _monedas) OpcionMenu(m.id, '${m.nombre} (${m.simbolo} ${m.codigo})')],
              seleccionado: c.monedaId,
              alElegir: _moneda,
              boton: (context, abrirCerrar) => ActionChip(
                tooltip: 'Moneda',
                avatar: const Icon(Icons.payments_outlined, size: 18, color: ColoresIcono.moneda),
                label: Text('${c.monedaSimbolo} ${c.monedaCodigo}'),
                onPressed: abrirCerrar,
              ),
            ),
          ),
        ),
        Expanded(
          child: _items.isEmpty
              ? Vacio(
                  icono: Icons.shopping_basket_outlined,
                  texto: 'Esta compra no tiene productos.',
                  accion: BotonMas(tooltip: 'Agregar productos', alTocar: _agregarNoPlaneados),
                )
              : _listaPorTienda(c.monedaSimbolo),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$comprados de ${_items.length} comprados', style: Theme.of(context).textTheme.bodySmall),
                      Text('Total: ${montoConMoneda(_total, c.monedaSimbolo)}', style: Theme.of(context).textTheme.titleLarge),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _cerrar,
                  icon: const Icon(Icons.lock_outline, color: ColoresIcono.info),
                  label: const Text('Cerrar compra'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _compra;
    return Scaffold(
      appBar: AppBar(
        title: const TituloApp(),
        actions: [
          const BotonSincronizar(),
          if (c != null) ...[
            if (_items.isNotEmpty)
              () {
                final ids = [for (final g in agruparPorTienda(_items)) g.id];
                return BotonOjo(
                  todoAbierto: ids.every(_tiendasAbiertas.contains),
                  alTocar: () => setState(() => alternarTodos(_tiendasAbiertas, ids)),
                );
              }(),
            IconButton(tooltip: 'Agregar no planeado', icon: const Icon(Icons.add, color: ColoresIcono.agregar), onPressed: _agregarNoPlaneados),
            PopupMenuButton<String>(
              onSelected: (v) => v == 'cancelar' ? _cancelar() : _cambiarFecha(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'fecha', child: Text('Cambiar fecha')),
                PopupMenuItem(value: 'cancelar', child: Text('Cancelar compra')),
              ],
            ),
          ],
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : c == null
              ? _elegirPlan()
              : _compraAbierta(c),
    );
  }
}

/// Campo numérico con rótulo («Cantidad», «Precio»): se graba al terminar de escribir
/// (Enter o al salir del campo).
class CampoNumero extends StatefulWidget {
  final String etiqueta;
  final String? prefijo;
  final String? sufijo;
  final double? valor;
  final bool decimales; // true: se muestra con 2 decimales (precios)
  final bool permitirVacio;
  final ValueChanged<double?> alCambiar;
  const CampoNumero({
    super.key,
    required this.etiqueta,
    this.prefijo,
    this.sufijo,
    required this.valor,
    this.decimales = true,
    this.permitirVacio = true,
    required this.alCambiar,
  });

  @override
  State<CampoNumero> createState() => _CampoNumeroState();
}

class _CampoNumeroState extends State<CampoNumero> {
  late final TextEditingController _ctl;
  final FocusNode _foco = FocusNode();

  String _texto(double? v) => v == null ? '' : (widget.decimales ? v.toStringAsFixed(2) : cantidad(v));

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: _texto(widget.valor));
    _foco.addListener(() {
      if (!_foco.hasFocus) _grabar();
    });
  }

  @override
  void didUpdateWidget(CampoNumero anterior) {
    super.didUpdateWidget(anterior);
    if (!_foco.hasFocus && anterior.valor != widget.valor) _ctl.text = _texto(widget.valor);
  }

  void _grabar() {
    final texto = _ctl.text.trim();
    final v = leerNumero(texto);
    final invalido = (texto.isNotEmpty && v == null) || (texto.isEmpty && !widget.permitirVacio);
    if (invalido) {
      _ctl.text = _texto(widget.valor);
      return;
    }
    if (v == widget.valor) return;
    widget.alCambiar(v);
  }

  @override
  void dispose() {
    _foco.dispose();
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _ctl,
        focusNode: _foco,
        textAlign: TextAlign.right,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          isDense: true,
          labelText: widget.etiqueta,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          prefixText: widget.prefijo == null ? null : '${widget.prefijo} ',
          suffixText: widget.sufijo,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        onSubmitted: (_) => _grabar(),
        onTapOutside: (_) => _foco.unfocus(),
      );
}
