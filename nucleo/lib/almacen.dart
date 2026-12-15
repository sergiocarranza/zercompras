// Lo que la app necesita de los datos, sin importar dónde están: en este equipo (Repositorio,
// SQLite local) o en el servidor central de Google Cloud (RepositorioRemoto, por HTTP).

import 'modelos.dart';

/// Versión de ZerShopping (app, servidor y API).
const String versionZer = '1.25.0';

/// Error con mensaje para mostrar al usuario.
class ErrorZer implements Exception {
  final String mensaje;
  const ErrorZer(this.mensaje);
  @override
  String toString() => mensaje;
}

abstract interface class Almacen {
  /// «Datos de este equipo» o «Servidor central: …».
  String get descripcion;
  Future<void> cerrar();

  /// Equipo donde se ingresan los datos nuevos: «mac», «iphone», «ipad», «android», «web»… («» = sin dato).
  /// Cada fila lo guarda (campo «origen») y las pantallas lo muestran con un ícono.
  String get origen;
  set origen(String valor);

  // Tipos
  Future<List<Tipo>> tipos();
  Future<int> crearTipo(String nombre);
  Future<void> renombrarTipo(int id, String nombre);
  Future<void> eliminarTipo(int id);

  // Tiendas
  Future<List<Tienda>> tiendas();
  Future<int> crearTienda(String nombre);
  Future<void> renombrarTienda(int id, String nombre);
  Future<void> eliminarTienda(int id);

  // Productos
  Future<List<Producto>> productos();
  Future<int> crearProducto(String nombre, int tipoId, String unidad);
  Future<void> editarProducto(int id, String nombre, int tipoId, String unidad);
  Future<void> eliminarProducto(int id);

  // Unidades
  Future<List<Unidad>> unidades();
  Future<int> crearUnidad(String nombre, String abreviatura);
  Future<void> editarUnidad(int id, String nombre, String abreviatura);
  Future<void> eliminarUnidad(int id);

  // Monedas
  Future<List<Moneda>> monedas();
  Future<Moneda?> monedaPredeterminada();
  Future<int> crearMoneda(String codigo, String nombre, String simbolo, {bool predeterminada = false});
  Future<void> editarMoneda(int id, String codigo, String nombre, String simbolo, {bool predeterminada = false});
  Future<void> marcarPredeterminada(int id);
  Future<void> eliminarMoneda(int id);

  // Planes
  Future<List<Plan>> planesActivos();
  Future<Plan?> plan(int id);
  Future<int> crearPlan([String? nombre]);
  Future<void> renombrarPlan(int id, String nombre);
  Future<void> eliminarPlan(int id);
  Future<List<Item>> itemsPlan(int planId);
  Future<int> agregarAPlan(int planId, Iterable<int> productoIds, {int? tiendaId});
  Future<void> cambiarCantidadPlan(int itemId, double cantidad);
  Future<void> cambiarTiendaPlan(int itemId, int? tiendaId);
  Future<void> cambiarDescripcionPlan(int itemId, String descripcion);
  Future<void> quitarDePlan(int itemId);

  // Compras
  Future<Compra?> compraAbierta();
  Future<Compra?> compra(int id);
  Future<List<Compra>> comprasCerradas();
  Future<int> iniciarCompra({int? planId, DateTime? fechaCompra, int? monedaId});
  Future<void> cambiarFechaCompra(int compraId, DateTime nueva);
  Future<void> cambiarMonedaCompra(int compraId, int monedaId);
  Future<void> cancelarCompra(int compraId);
  Future<void> archivarCompra(int compraId, bool archivada);
  Future<List<Item>> itemsCompra(int compraId);
  Future<int> agregarACompra(int compraId, Iterable<int> productoIds);
  Future<void> marcarComprado(int itemId, bool comprado);
  Future<void> cambiarPrecio(int itemId, double? precio);
  Future<void> cambiarCantidadCompra(int itemId, double cantidad);
  Future<void> cambiarTiendaCompra(int itemId, int? tiendaId);
  Future<void> quitarDeCompra(int itemId);
  Future<double> totalMarcado(int compraId);
  Future<int> pendientes(int compraId);
  Future<CierreCompra> cerrarCompra(int compraId, {bool pendientesAPlanNuevo = false});

  // Sincronización entre equipos (solo suma lo que falta de cada lado)
  Future<Map<String, dynamic>> exportar();
  Future<Map<String, int>> importar(Map<String, dynamic> paquete);
  /// Suma [paquete] y devuelve {"agregados": {...}, "paquete": todo lo de este almacén}.
  Future<Map<String, dynamic>> sincronizar(Map<String, dynamic> paquete);
}
