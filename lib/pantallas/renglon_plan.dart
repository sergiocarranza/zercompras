// Ventana para agregar un producto al plan: categoría → producto → cantidad → tienda (y descripción opcional).
// Se usa desde el botón «Agregar producto» del plan y al marcar un producto en la lista grande (ahí el
// producto ya viene elegido).

import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../util/formato.dart';
import 'comunes.dart';

/// Lo que se pidió para un renglón del plan.
typedef RenglonPlan = ({int productoId, int? tiendaId, double cantidad, String descripcion});

/// Abre la ventana. Con [producto] la categoría y el producto ya vienen elegidos (no se cambian acá).
/// [excluir]: productos que ya están en el plan (no se ofrecen). [inicial]: valores para editar lo ya pedido.
Future<RenglonPlan?> pedirRenglonPlan(
  BuildContext context, {
  Producto? producto,
  Set<int> excluir = const {},
  RenglonPlan? inicial,
  int? tiendaInicial,
}) async {
  final tipos = await repo.tipos();
  final productos = await repo.productos();
  final tiendas = await repo.tiendas();
  if (!context.mounted) return null;

  int? tipoId = producto?.tipoId;
  int? productoId = producto?.id;
  int tiendaId = inicial?.tiendaId ?? tiendaInicial ?? 0; // 0 = sin tienda
  final cantidadCtl = TextEditingController(text: cantidad(inicial?.cantidad ?? 1));
  final descripcionCtl = TextEditingController(text: inicial?.descripcion ?? '');
  String? error;

  return showDialog<RenglonPlan>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setDlg) {
        // Sin categoría elegida se ofrecen todos; con categoría, solo los de esa categoría.
        final delTipo = [
          for (final p in productos)
            if ((tipoId == null || p.tipoId == tipoId) && (!excluir.contains(p.id) || p.id == producto?.id)) p
        ];
        Producto? elegido;
        for (final p in productos) {
          if (p.id == productoId) elegido = p;
        }

        void guardar() {
          final v = leerNumero(cantidadCtl.text);
          if (productoId == null) {
            setDlg(() => error = 'Elegí el producto.');
            return;
          }
          if (v == null || v <= 0) {
            setDlg(() => error = 'La cantidad debe ser mayor que cero.');
            return;
          }
          Navigator.pop<RenglonPlan>(d, (
            productoId: productoId!,
            tiendaId: tiendaId == 0 ? null : tiendaId,
            cantidad: v,
            descripcion: descripcionCtl.text.trim(),
          ));
        }

        final tema = Theme.of(d);
        return AlertDialog(
          title: const Text('Agregar al plan'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (producto != null) ...[
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Categoría'),
                      child: Text(producto.tipoNombre),
                    ),
                    const SizedBox(height: 12),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Producto'),
                      child: Text(producto.nombre, style: tema.textTheme.titleMedium),
                    ),
                  ] else ...[
                    CampoDesplegable<int>(
                      etiqueta: 'Categoría',
                      autofocus: true,
                      opciones: [const OpcionMenu(0, 'Todas'), for (final t in tipos) OpcionMenu(t.id, t.nombre)],
                      valor: tipoId ?? 0,
                      alCambiar: (v) => setDlg(() {
                        tipoId = v == 0 ? null : v;
                        if (v != 0 && elegido != null && elegido!.tipoId != v) productoId = null;
                        error = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    if (delTipo.isEmpty)
                      Text('No quedan productos para agregar${tipoId == null ? '' : ' en esta categoría'}.',
                          style: tema.textTheme.bodySmall)
                    else
                      CampoDesplegable<int>(
                        etiqueta: 'Producto',
                        pista: 'Elegí el producto',
                        opciones: [for (final p in delTipo) OpcionMenu(p.id, p.nombre)],
                        valor: productoId,
                        alCambiar: (v) => setDlg(() {
                          productoId = v;
                          // Elegir el producto también fija su categoría.
                          for (final p in productos) {
                            if (p.id == v) tipoId = p.tipoId;
                          }
                          error = null;
                        }),
                      ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: cantidadCtl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Cantidad',
                      suffixText: (elegido?.unidad ?? '').isEmpty ? null : elegido!.unidad,
                    ),
                    onSubmitted: (_) => guardar(),
                  ),
                  const SizedBox(height: 12),
                  CampoDesplegable<int>(
                    etiqueta: 'Tienda',
                    opciones: [const OpcionMenu(0, 'Sin tienda'), for (final t in tiendas) OpcionMenu(t.id, t.nombre)],
                    valor: tiendaId,
                    alCambiar: (v) => setDlg(() => tiendaId = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descripcionCtl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Descripción (opcional)',
                      hintText: 'Marca, tamaño, detalle…',
                    ),
                    onSubmitted: (_) => guardar(),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!, style: TextStyle(color: tema.colorScheme.error)),
                    ),
                ],
              ),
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

/// Agrega al plan lo pedido en la ventana: el producto y, si hace falta, su tienda, cantidad y descripción.
Future<void> agregarRenglonesAPlan(int planId, List<RenglonPlan> renglones) async {
  if (renglones.isEmpty) return;
  // Primero se agregan sin tienda (así entran todos de una vez) y después se completa cada renglón.
  await repo.agregarAPlan(planId, [for (final r in renglones) r.productoId]);
  final items = await repo.itemsPlan(planId);
  for (final r in renglones) {
    for (final it in items) {
      if (it.productoId != r.productoId) continue;
      if (r.tiendaId != null && it.tiendaId != r.tiendaId) await repo.cambiarTiendaPlan(it.id, r.tiendaId);
      if (r.cantidad != it.cantidad) await repo.cambiarCantidadPlan(it.id, r.cantidad);
      if (r.descripcion.isNotEmpty) await repo.cambiarDescripcionPlan(it.id, r.descripcion);
    }
  }
}
