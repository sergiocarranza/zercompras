// Compras cerradas: encabezado «Compra # xxxx · Cerrada: dd/mm/aaaa · total gastado» y su detalle.
// v1.24.0: cada compra se puede archivar (preguntando antes): deja de verse, salvo con «Ver archivadas».

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../util/formato.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'logo.dart';

class PantallaHistorial extends StatefulWidget {
  const PantallaHistorial({super.key});

  @override
  State<PantallaHistorial> createState() => _PantallaHistorialState();
}

class _PantallaHistorialState extends State<PantallaHistorial> {
  List<Compra>? _compras;
  bool _verArchivadas = false;
  /// v1.27.0: compras desplegadas (tocar la fila) y sus productos ya leídos.
  final Set<int> _abiertas = {};
  final Map<int, List<Item>> _productos = {};

  Future<void> _alternar(Compra c) async {
    if (_abiertas.remove(c.id)) {
      setState(() {});
      return;
    }
    final items = _productos[c.id] ?? await repo.itemsCompra(c.id);
    if (!mounted) return;
    setState(() {
      _productos[c.id] = items;
      _abiertas.add(c.id);
    });
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cs = await repo.comprasCerradas();
    _productos.clear();
    for (final id in _abiertas) {
      _productos[id] = await repo.itemsCompra(id);
    }
    if (mounted) setState(() => _compras = cs);
  }

  Future<void> _archivar(Compra c) async {
    final ok = await confirmar(
      context,
      'Archivar compra',
      '¿Archivar ${numeroCompra(c.numero)} (${montoConMoneda(c.total, c.monedaSimbolo)})?\n\n'
          'Deja de verse en el Historial. No se borra nada: se puede ver y desarchivar con «Ver archivadas».',
      si: 'Archivar',
      no: 'Cancelar',
    );
    if (!ok || !mounted) return;
    if (await intentar(context, () => repo.archivarCompra(c.id, true)) && mounted) {
      avisar(context, '${numeroCompra(c.numero)} archivada.');
    }
    await _cargar();
  }

  Future<void> _desarchivar(Compra c) async {
    if (await intentar(context, () => repo.archivarCompra(c.id, false)) && mounted) {
      avisar(context, '${numeroCompra(c.numero)} vuelve al Historial.');
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final todas = _compras;
    final archivadas = (todas ?? const <Compra>[]).where((c) => c.archivada).length;
    final compras = todas?.where((c) => _verArchivadas || !c.archivada).toList();
    // Total general por moneda: «S/ 120.00 · US$ 30.00»
    final porMoneda = <String, double>{};
    for (final c in compras ?? const <Compra>[]) {
      porMoneda[c.monedaSimbolo] = (porMoneda[c.monedaSimbolo] ?? 0) + c.total;
    }
    final totalGeneral = porMoneda.entries.map((e) => montoConMoneda(e.value, e.key)).join(' · ');
    return Scaffold(
      appBar: AppBar(title: const TituloApp(), actions: [
        // Ver u ocultar las archivadas (solo si hay alguna).
        if (archivadas > 0)
          IconButton(
            tooltip: _verArchivadas ? 'Ocultar archivadas' : 'Ver archivadas ($archivadas)',
            isSelected: _verArchivadas,
            icon: Badge(
              isLabelVisible: !_verArchivadas,
              label: Text('$archivadas'),
              child: Opacity(opacity: _verArchivadas ? 1 : 0.85, child: const IconoArchivar(tamano: 26)),
            ),
            onPressed: () => setState(() => _verArchivadas = !_verArchivadas),
          ),
        const BotonSincronizar(),
      ]),
      body: compras == null
          ? const Center(child: CircularProgressIndicator())
          : compras.isEmpty
              ? Vacio(
                  icono: Icons.receipt_long,
                  texto: archivadas > 0
                      ? 'No hay compras a la vista.\n$archivadas archivada(s): tocá el ícono de archivo, arriba, para verlas.'
                      : 'Todavía no hay compras cerradas.')
              : RefreshIndicator(
                  onRefresh: _cargar,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Text('${compras.length} compra(s) · $totalGeneral en total',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                      for (final c in compras)
                        _EncabezadoCompra(
                          compra: c,
                          abierta: _abiertas.contains(c.id),
                          productos: _productos[c.id],
                          alTocar: () => _alternar(c),
                          alArchivar: c.archivada ? () => _desarchivar(c) : () => _archivar(c),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _EncabezadoCompra extends StatelessWidget {
  final Compra compra;
  /// v1.27.0: tocar la fila despliega sus productos (por tienda, con subtotal); ya no abre otra pantalla.
  final bool abierta;
  final List<Item>? productos;
  final VoidCallback alTocar;
  /// Archivar (pregunta antes) o, si ya está archivada, desarchivar.
  final VoidCallback alArchivar;
  const _EncabezadoCompra({
    required this.compra,
    required this.abierta,
    required this.productos,
    required this.alTocar,
    required this.alArchivar,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      // Las archivadas (solo con «Ver archivadas») se ven más tenues.
      color: compra.archivada ? tema.colorScheme.surfaceContainerHighest : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(numeroCompra(compra.numero), style: tema.textTheme.titleMedium),
                      const SizedBox(width: 6),
                      IconoOrigen(compra.origen),
                      if (compra.archivada) ...[
                        const SizedBox(width: 8),
                        Text('Archivada', style: tema.textTheme.labelSmall?.copyWith(color: ColoresIcono.recibo)),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text('Cerrada: ${fecha(compra.cerrada ?? compra.fecha)}', style: tema.textTheme.bodyMedium),
                    Text(
                      '${compra.cantidadComprados} de ${compra.cantidadItems} producto(s)'
                      '${compra.planNombre != null ? ' · ${compra.planNombre}' : ''}',
                      style: tema.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Total gastado', style: tema.textTheme.labelSmall),
                  Text(montoConMoneda(compra.total, compra.monedaSimbolo),
                      style: tema.textTheme.titleLarge?.copyWith(color: tema.colorScheme.primary)),
                ],
              ),
              // v1.26.0: botón directo con el ícono de archivar (antes, menú «⋮»). En una archivada, desarchiva.
              IconButton(
                tooltip: compra.archivada ? 'Desarchivar' : 'Archivar',
                onPressed: alArchivar,
                icon: Opacity(opacity: compra.archivada ? 0.55 : 1, child: const IconoArchivar(tamano: 26)),
              ),
            ],
          ),
          if (abierta && productos != null) ...[
            const Divider(height: 16),
            if (productos!.any((i) => i.comprado))
              ProductosPorTienda(items: productos!.where((i) => i.comprado).toList(), simbolo: compra.monedaSimbolo),
            if (productos!.any((i) => !i.comprado)) ...[
              const SizedBox(height: 10),
              Text('No comprados (${productos!.where((i) => !i.comprado).length})',
                  style: tema.textTheme.labelLarge?.copyWith(color: tema.colorScheme.outline)),
              ProductosPorTienda(items: productos!.where((i) => !i.comprado).toList()),
            ],
          ],
          ]),
        ),
      ),
    );
  }
}

class DetalleCompra extends StatefulWidget {
  final int compraId;
  const DetalleCompra({super.key, required this.compraId});

  @override
  State<DetalleCompra> createState() => _DetalleCompraState();
}

class _DetalleCompraState extends State<DetalleCompra> {
  Compra? _compra;
  List<Item> _items = [];
  /// v1.25.0: los comprados van por tienda; cada tienda empieza replegada y se despliega al tocarla.
  final Set<int> _tiendasAbiertas = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final c = await repo.compra(widget.compraId);
    final items = await repo.itemsCompra(widget.compraId);
    if (!mounted) return;
    setState(() {
      _compra = c;
      _items = items;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _compra;
    final tema = Theme.of(context);
    final comprados = _items.where((i) => i.comprado).toList();
    final noComprados = _items.where((i) => !i.comprado).toList();
    final numeros = numerarPorTienda(comprados);
    return Scaffold(
      appBar: AppBar(title: Text(c == null ? 'Compra' : numeroCompra(c.numero))),
      body: c == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Container(
                  color: tema.colorScheme.surfaceContainerHighest,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text(numeroCompra(c.numero), style: tema.textTheme.titleLarge),
                        const SizedBox(width: 8),
                        IconoOrigen(c.origen, lado: 20),
                      ]),
                      Text('Fecha de compra: ${fecha(c.fecha)}'),
                      if (c.cerrada != null) Text('Cerrada: ${fecha(c.cerrada!)}'),
                      if (c.planNombre != null) Text('Plan: ${c.planNombre}'),
                      const SizedBox(height: 8),
                      Text('Total gastado: ${montoConMoneda(c.total, c.monedaSimbolo)} (${c.monedaCodigo})',
                          style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.primary)),
                    ],
                  ),
                ),
                // v1.25.0: lo comprado, agrupado por tienda. Cada tienda muestra siempre su subtotal (suman el Total
                // gastado) y se despliega o repliega al tocarla; los productos van numerados 1, 2, 3…
                _titulo(context, 'Comprados (${comprados.length})'),
                for (final g in agruparPorTienda(comprados)) ...[
                  EncabezadoPlegable(
                    titulo: g.nombre,
                    abierto: _tiendasAbiertas.contains(g.id),
                    alTocar: () => setState(() {
                      if (!_tiendasAbiertas.remove(g.id)) _tiendasAbiertas.add(g.id);
                    }),
                    detalle: '${g.items.length == 1 ? '1 producto' : '${g.items.length} productos'} · '
                        '${montoConMoneda(g.items.fold<double>(0, (s, i) => s + (i.precio ?? 0)), c.monedaSimbolo)}',
                  ),
                  const Divider(height: 1),
                  if (_tiendasAbiertas.contains(g.id))
                    for (final it in g.items) _fila(context, it, numeros[it.id]),
                ],
                if (noComprados.isNotEmpty) ...[
                  _titulo(context, 'No comprados (${noComprados.length})'),
                  for (final it in noComprados) _fila(context, it, null),
                ],
              ],
            ),
    );
  }

  Widget _titulo(BuildContext context, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(t.toUpperCase(),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  Widget _fila(BuildContext context, Item it, int? numero) => ListTile(
        dense: true,
        leading: Icon(it.comprado ? Icons.check_box : Icons.check_box_outline_blank,
            color: it.comprado ? ColoresIcono.agregar : ColoresIcono.info),
        title: Row(children: [
          if (numero != null) ...[NumeroFila(numero), const SizedBox(width: 6)],
          Flexible(child: Text(it.producto)),
          const SizedBox(width: 6),
          IconoOrigen(it.origen),
        ]),
        subtitle: Text([
          if (it.descripcion.isNotEmpty) it.descripcion,
          cantidadConUnidad(it.cantidad, it.unidad),
          it.tienda ?? 'Sin tienda',
          if (!it.planeado) 'no planeado',
        ].join(' · ')),
        trailing: Text(it.precio == null ? '—' : montoConMoneda(it.precio!, _compra?.monedaSimbolo ?? 'S/')),
      );
}
