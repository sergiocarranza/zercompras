// Compras cerradas: encabezado «Compra # xxxx · Cerrada: dd/mm/aaaa · total gastado» y su detalle.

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

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cs = await repo.comprasCerradas();
    if (mounted) setState(() => _compras = cs);
  }

  @override
  Widget build(BuildContext context) {
    final compras = _compras;
    // Total general por moneda: «S/ 120.00 · US$ 30.00»
    final porMoneda = <String, double>{};
    for (final c in compras ?? const <Compra>[]) {
      porMoneda[c.monedaSimbolo] = (porMoneda[c.monedaSimbolo] ?? 0) + c.total;
    }
    final totalGeneral = porMoneda.entries.map((e) => montoConMoneda(e.value, e.key)).join(' · ');
    return Scaffold(
      appBar: AppBar(title: const TituloApp(), actions: const [BotonSincronizar()]),
      body: compras == null
          ? const Center(child: CircularProgressIndicator())
          : compras.isEmpty
              ? const Vacio(icono: Icons.receipt_long, texto: 'Todavía no hay compras cerradas.')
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
                      for (final c in compras) _EncabezadoCompra(compra: c),
                    ],
                  ),
                ),
    );
  }
}

class _EncabezadoCompra extends StatelessWidget {
  final Compra compra;
  const _EncabezadoCompra({required this.compra});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => DetalleCompra(compraId: compra.id))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(numeroCompra(compra.numero), style: tema.textTheme.titleMedium),
                      const SizedBox(width: 6),
                      IconoOrigen(compra.origen),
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
            ],
          ),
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
                // v1.23.0: subtotal por tienda de lo comprado (suman el Total gastado).
                if (comprados.isNotEmpty) ...[
                  _titulo(context, 'Subtotal por tienda'),
                  for (final g in agruparPorTienda(comprados))
                    ListTile(
                      dense: true,
                      leading: const IconoTienda(tamano: 22),
                      title: Text(g.nombre),
                      subtitle: Text(g.items.length == 1 ? '1 producto' : '${g.items.length} productos'),
                      trailing: Text(
                          montoConMoneda(g.items.fold<double>(0, (s, i) => s + (i.precio ?? 0)), c.monedaSimbolo),
                          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    ),
                ],
                _titulo(context, 'Comprados (${comprados.length})'),
                for (final it in comprados) _fila(context, it),
                if (noComprados.isNotEmpty) ...[
                  _titulo(context, 'No comprados (${noComprados.length})'),
                  for (final it in noComprados) _fila(context, it),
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

  Widget _fila(BuildContext context, Item it) => ListTile(
        dense: true,
        leading: Icon(it.comprado ? Icons.check_box : Icons.check_box_outline_blank,
            color: it.comprado ? ColoresIcono.agregar : ColoresIcono.info),
        title: Row(children: [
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
