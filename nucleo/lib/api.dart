// API del servidor central: POST /api/<método> con los argumentos en JSON; responde
// {"resultado": …} o, si algo falla, {"error": "mensaje"} con código 400.
// ejecutar() la usa el servidor; RepositorioRemoto (remoto.dart) es el otro extremo.

import 'almacen.dart';
import 'modelos.dart';

/// Para los métodos que no devuelven nada.
Future<Object?> _v(Future<void> f) async {
  await f;
  return null;
}

Object? _json(Object? r) {
  if (r is Fila) return r.aFila();
  if (r is Iterable) return r.map(_json).toList();
  return r;
}

int _i(Map<String, dynamic> a, String k) => (a[k] as num).toInt();
int? _io(Map<String, dynamic> a, String k) => (a[k] as num?)?.toInt();
double _d(Map<String, dynamic> a, String k) => (a[k] as num).toDouble();
double? _do(Map<String, dynamic> a, String k) => (a[k] as num?)?.toDouble();
String _s(Map<String, dynamic> a, String k) => (a[k] as String?) ?? '';
bool _b(Map<String, dynamic> a, String k) => (a[k] as bool?) ?? false;
List<int> _li(Map<String, dynamic> a, String k) => [for (final v in (a[k] as List? ?? const [])) (v as num).toInt()];
Map<String, dynamic> _m(Map<String, dynamic> a, String k) => (a[k] as Map).cast<String, dynamic>();
DateTime? _f(Map<String, dynamic> a, String k) => a[k] == null ? null : DateTime.parse(a[k] as String);

/// Ejecuta [metodo] sobre [x] con los argumentos [a] y devuelve el resultado listo para JSON.
Future<Object?> ejecutar(Almacen x, String metodo, Map<String, dynamic> a) async {
  final Object? r = switch (metodo) {
    'tipos' => await x.tipos(),
    'crearTipo' => await x.crearTipo(_s(a, 'nombre')),
    'renombrarTipo' => await _v(x.renombrarTipo(_i(a, 'id'), _s(a, 'nombre'))),
    'eliminarTipo' => await _v(x.eliminarTipo(_i(a, 'id'))),
    'tiendas' => await x.tiendas(),
    'crearTienda' => await x.crearTienda(_s(a, 'nombre')),
    'renombrarTienda' => await _v(x.renombrarTienda(_i(a, 'id'), _s(a, 'nombre'))),
    'eliminarTienda' => await _v(x.eliminarTienda(_i(a, 'id'))),
    'productos' => await x.productos(),
    'crearProducto' => await x.crearProducto(_s(a, 'nombre'), _i(a, 'tipoId'), _s(a, 'unidad')),
    'editarProducto' => await _v(x.editarProducto(_i(a, 'id'), _s(a, 'nombre'), _i(a, 'tipoId'), _s(a, 'unidad'))),
    'eliminarProducto' => await _v(x.eliminarProducto(_i(a, 'id'))),
    'unidades' => await x.unidades(),
    'crearUnidad' => await x.crearUnidad(_s(a, 'nombre'), _s(a, 'abreviatura')),
    'editarUnidad' => await _v(x.editarUnidad(_i(a, 'id'), _s(a, 'nombre'), _s(a, 'abreviatura'))),
    'eliminarUnidad' => await _v(x.eliminarUnidad(_i(a, 'id'))),
    'monedas' => await x.monedas(),
    'monedaPredeterminada' => await x.monedaPredeterminada(),
    'crearMoneda' => await x.crearMoneda(_s(a, 'codigo'), _s(a, 'nombre'), _s(a, 'simbolo'),
        predeterminada: _b(a, 'predeterminada')),
    'editarMoneda' => await _v(x.editarMoneda(_i(a, 'id'), _s(a, 'codigo'), _s(a, 'nombre'), _s(a, 'simbolo'),
        predeterminada: _b(a, 'predeterminada'))),
    'marcarPredeterminada' => await _v(x.marcarPredeterminada(_i(a, 'id'))),
    'eliminarMoneda' => await _v(x.eliminarMoneda(_i(a, 'id'))),
    'planesActivos' => await x.planesActivos(),
    'plan' => await x.plan(_i(a, 'id')),
    'crearPlan' => await x.crearPlan(a['nombre'] as String?),
    'renombrarPlan' => await _v(x.renombrarPlan(_i(a, 'id'), _s(a, 'nombre'))),
    'eliminarPlan' => await _v(x.eliminarPlan(_i(a, 'id'))),
    'itemsPlan' => await x.itemsPlan(_i(a, 'planId')),
    'agregarAPlan' => await x.agregarAPlan(_i(a, 'planId'), _li(a, 'productoIds'), tiendaId: _io(a, 'tiendaId')),
    'cambiarCantidadPlan' => await _v(x.cambiarCantidadPlan(_i(a, 'itemId'), _d(a, 'cantidad'))),
    'cambiarTiendaPlan' => await _v(x.cambiarTiendaPlan(_i(a, 'itemId'), _io(a, 'tiendaId'))),
    'cambiarDescripcionPlan' => await _v(x.cambiarDescripcionPlan(_i(a, 'itemId'), _s(a, 'descripcion'))),
    'quitarDePlan' => await _v(x.quitarDePlan(_i(a, 'itemId'))),
    'compraAbierta' => await x.compraAbierta(),
    'compra' => await x.compra(_i(a, 'id')),
    'comprasCerradas' => await x.comprasCerradas(),
    'iniciarCompra' => await x.iniciarCompra(
        planId: _io(a, 'planId'), fechaCompra: _f(a, 'fecha'), monedaId: _io(a, 'monedaId')),
    'cambiarFechaCompra' => await _v(x.cambiarFechaCompra(_i(a, 'compraId'), _f(a, 'fecha')!)),
    'cambiarMonedaCompra' => await _v(x.cambiarMonedaCompra(_i(a, 'compraId'), _i(a, 'monedaId'))),
    'cancelarCompra' => await _v(x.cancelarCompra(_i(a, 'compraId'))),
    'archivarCompra' => await _v(x.archivarCompra(_i(a, 'compraId'), _b(a, 'archivada'))),
    'itemsCompra' => await x.itemsCompra(_i(a, 'compraId')),
    'agregarACompra' => await x.agregarACompra(_i(a, 'compraId'), _li(a, 'productoIds')),
    'marcarComprado' => await _v(x.marcarComprado(_i(a, 'itemId'), _b(a, 'comprado'))),
    'cambiarPrecio' => await _v(x.cambiarPrecio(_i(a, 'itemId'), _do(a, 'precio'))),
    'cambiarCantidadCompra' => await _v(x.cambiarCantidadCompra(_i(a, 'itemId'), _d(a, 'cantidad'))),
    'cambiarTiendaCompra' => await _v(x.cambiarTiendaCompra(_i(a, 'itemId'), _io(a, 'tiendaId'))),
    'quitarDeCompra' => await _v(x.quitarDeCompra(_i(a, 'itemId'))),
    'totalMarcado' => await x.totalMarcado(_i(a, 'compraId')),
    'pendientes' => await x.pendientes(_i(a, 'compraId')),
    'cerrarCompra' => await x.cerrarCompra(_i(a, 'compraId'), pendientesAPlanNuevo: _b(a, 'pendientesAPlanNuevo')),
    'exportar' => await x.exportar(),
    'importar' => await x.importar(_m(a, 'paquete')),
    'sincronizar' => await x.sincronizar(_m(a, 'paquete')),
    _ => throw ErrorZer('Método desconocido: $metodo'),
  };
  return _json(r);
}
