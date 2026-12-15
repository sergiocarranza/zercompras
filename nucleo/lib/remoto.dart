// Cliente del servidor central (ver api.dart): cada método es un POST /api/<método>.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'almacen.dart';
import 'modelos.dart';

typedef _F = Map<String, Object?>;

class RepositorioRemoto implements Almacen {
  /// Dirección del servidor, terminada en «/» (por ejemplo https://tipocambio.xxx.ts.net:8443/).
  final Uri base;
  final http.Client _cliente;
  final Duration espera;

  /// Equipo que manda los datos: viaja en el encabezado X-Origen y el servidor lo guarda en cada fila nueva.
  @override
  String origen = '';

  RepositorioRemoto(Uri base, {http.Client? cliente, this.espera = const Duration(seconds: 20)})
      : base = base.path.endsWith('/') ? base : base.replace(path: '${base.path}/'),
        _cliente = cliente ?? http.Client();

  /// Arma la dirección a partir de lo que escribió el usuario («mi-mac.local» o «mi-mac.xxx.ts.net:8443»
  /// también valen). Sin esquema usa [esquema]; sin puerto y con http, [puerto] (3003, el de la Mac).
  static Uri? leerDireccion(String texto, {String esquema = 'https', int? puerto}) {
    var t = texto.trim();
    if (t.isEmpty) return null;
    if (!t.contains('://')) t = '$esquema://$t';
    var u = Uri.tryParse(t);
    if (u == null || u.host.isEmpty || !(u.scheme == 'http' || u.scheme == 'https')) return null;
    if (!u.hasPort && puerto != null && u.scheme == 'http') u = u.replace(port: puerto);
    return u.replace(path: u.path.endsWith('/') ? u.path : '${u.path}/', query: null, fragment: null);
  }

  /// Dirección de la Mac para sincronizar: sin esquema va por http y al puerto 3003.
  static Uri? leerDireccionMac(String texto) => leerDireccion(texto, esquema: 'http', puerto: 3003);

  @override
  String get descripcion => 'Servidor central: ${base.host}${base.hasPort ? ':${base.port}' : ''}';

  /// Aviso de la Mac (GET /api/aviso; ver ServidorZer.aviso), o null si no responde.
  Future<int?> aviso() async {
    try {
      final r = await _cliente.get(base.resolve('api/aviso')).timeout(const Duration(seconds: 4));
      if (r.statusCode != 200) return null;
      return ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['aviso'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  /// Comprueba que la dirección responde y es un servidor de ZerShopping. Devuelve su versión.
  Future<String> probar() async {
    final http.Response r;
    try {
      r = await _cliente.get(base.resolve('api/version')).timeout(const Duration(seconds: 8));
    } catch (_) {
      throw ErrorZer('No responde ${base.host}. ¿Está encendido Tailscale en este equipo?');
    }
    if (r.statusCode != 200) throw ErrorZer('${base.host} respondió ${r.statusCode}: no parece un servidor de ZerShopping.');
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (!const ['ZerCompras', 'ZerShopping'].contains(j['app'])) throw const FormatException();
      return j['version'] as String;
    } catch (_) {
      throw ErrorZer('${base.host} no es un servidor de ZerShopping.');
    }
  }

  Future<Object?> _llamar(String metodo, [Map<String, Object?> args = const {}]) async {
    final http.Response r;
    try {
      r = await _cliente
          .post(base.resolve('api/$metodo'),
              headers: {
                'Content-Type': 'application/json; charset=utf-8',
                if (origen.isNotEmpty) 'X-Origen': origen,
              },
              body: jsonEncode(args))
          .timeout(espera);
    } catch (_) {
      throw ErrorZer('No se pudo conectar con el servidor central (${base.host}). '
          'Revisá la conexión a internet y que Tailscale esté encendido.');
    }
    Object? cuerpo;
    try {
      cuerpo = r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      cuerpo = null;
    }
    if (r.statusCode != 200) {
      final msg = cuerpo is Map && cuerpo['error'] is String ? cuerpo['error'] as String : null;
      throw ErrorZer(msg ?? 'El servidor central respondió con un error (${r.statusCode}).');
    }
    return cuerpo is Map ? cuerpo['resultado'] : null;
  }

  static List<_F> _filas(Object? x) => [for (final f in (x as List)) (f as Map).cast<String, Object?>()];
  static _F? _fila(Object? x) => x == null ? null : (x as Map).cast<String, Object?>();
  static int _int(Object? x) => (x as num).toInt();

  @override
  Future<void> cerrar() async => _cliente.close();

  // Tipos
  @override
  Future<List<Tipo>> tipos() async => _filas(await _llamar('tipos')).map(Tipo.desdeFila).toList();
  @override
  Future<int> crearTipo(String nombre) async => _int(await _llamar('crearTipo', {'nombre': nombre}));
  @override
  Future<void> renombrarTipo(int id, String nombre) => _llamar('renombrarTipo', {'id': id, 'nombre': nombre});
  @override
  Future<void> eliminarTipo(int id) => _llamar('eliminarTipo', {'id': id});

  // Tiendas
  @override
  Future<List<Tienda>> tiendas() async => _filas(await _llamar('tiendas')).map(Tienda.desdeFila).toList();
  @override
  Future<int> crearTienda(String nombre) async => _int(await _llamar('crearTienda', {'nombre': nombre}));
  @override
  Future<void> renombrarTienda(int id, String nombre) => _llamar('renombrarTienda', {'id': id, 'nombre': nombre});
  @override
  Future<void> eliminarTienda(int id) => _llamar('eliminarTienda', {'id': id});

  // Productos
  @override
  Future<List<Producto>> productos() async => _filas(await _llamar('productos')).map(Producto.desdeFila).toList();
  @override
  Future<int> crearProducto(String nombre, int tipoId, String unidad) async =>
      _int(await _llamar('crearProducto', {'nombre': nombre, 'tipoId': tipoId, 'unidad': unidad}));
  @override
  Future<void> editarProducto(int id, String nombre, int tipoId, String unidad) =>
      _llamar('editarProducto', {'id': id, 'nombre': nombre, 'tipoId': tipoId, 'unidad': unidad});
  @override
  Future<void> eliminarProducto(int id) => _llamar('eliminarProducto', {'id': id});

  // Unidades
  @override
  Future<List<Unidad>> unidades() async => _filas(await _llamar('unidades')).map(Unidad.desdeFila).toList();
  @override
  Future<int> crearUnidad(String nombre, String abreviatura) async =>
      _int(await _llamar('crearUnidad', {'nombre': nombre, 'abreviatura': abreviatura}));
  @override
  Future<void> editarUnidad(int id, String nombre, String abreviatura) =>
      _llamar('editarUnidad', {'id': id, 'nombre': nombre, 'abreviatura': abreviatura});
  @override
  Future<void> eliminarUnidad(int id) => _llamar('eliminarUnidad', {'id': id});

  // Monedas
  @override
  Future<List<Moneda>> monedas() async => _filas(await _llamar('monedas')).map(Moneda.desdeFila).toList();
  @override
  Future<Moneda?> monedaPredeterminada() async {
    final f = _fila(await _llamar('monedaPredeterminada'));
    return f == null ? null : Moneda.desdeFila(f);
  }

  @override
  Future<int> crearMoneda(String codigo, String nombre, String simbolo, {bool predeterminada = false}) async =>
      _int(await _llamar('crearMoneda',
          {'codigo': codigo, 'nombre': nombre, 'simbolo': simbolo, 'predeterminada': predeterminada}));
  @override
  Future<void> editarMoneda(int id, String codigo, String nombre, String simbolo, {bool predeterminada = false}) =>
      _llamar('editarMoneda',
          {'id': id, 'codigo': codigo, 'nombre': nombre, 'simbolo': simbolo, 'predeterminada': predeterminada});
  @override
  Future<void> marcarPredeterminada(int id) => _llamar('marcarPredeterminada', {'id': id});
  @override
  Future<void> eliminarMoneda(int id) => _llamar('eliminarMoneda', {'id': id});

  // Planes
  @override
  Future<List<Plan>> planesActivos() async => _filas(await _llamar('planesActivos')).map(Plan.desdeFila).toList();
  @override
  Future<Plan?> plan(int id) async {
    final f = _fila(await _llamar('plan', {'id': id}));
    return f == null ? null : Plan.desdeFila(f);
  }

  @override
  Future<int> crearPlan([String? nombre]) async => _int(await _llamar('crearPlan', {'nombre': nombre}));
  @override
  Future<void> renombrarPlan(int id, String nombre) => _llamar('renombrarPlan', {'id': id, 'nombre': nombre});
  @override
  Future<void> eliminarPlan(int id) => _llamar('eliminarPlan', {'id': id});
  @override
  Future<List<Item>> itemsPlan(int planId) async =>
      _filas(await _llamar('itemsPlan', {'planId': planId})).map(Item.desdeFila).toList();
  @override
  Future<int> agregarAPlan(int planId, Iterable<int> productoIds, {int? tiendaId}) async => _int(await _llamar(
      'agregarAPlan', {'planId': planId, 'productoIds': productoIds.toList(), 'tiendaId': tiendaId}));
  @override
  Future<void> cambiarCantidadPlan(int itemId, double cantidad) =>
      _llamar('cambiarCantidadPlan', {'itemId': itemId, 'cantidad': cantidad});
  @override
  Future<void> cambiarTiendaPlan(int itemId, int? tiendaId) =>
      _llamar('cambiarTiendaPlan', {'itemId': itemId, 'tiendaId': tiendaId});
  @override
  Future<void> cambiarDescripcionPlan(int itemId, String descripcion) =>
      _llamar('cambiarDescripcionPlan', {'itemId': itemId, 'descripcion': descripcion});
  @override
  Future<void> quitarDePlan(int itemId) => _llamar('quitarDePlan', {'itemId': itemId});

  // Compras
  @override
  Future<Compra?> compraAbierta() async {
    final f = _fila(await _llamar('compraAbierta'));
    return f == null ? null : Compra.desdeFila(f);
  }

  @override
  Future<Compra?> compra(int id) async {
    final f = _fila(await _llamar('compra', {'id': id}));
    return f == null ? null : Compra.desdeFila(f);
  }

  @override
  Future<List<Compra>> comprasCerradas() async =>
      _filas(await _llamar('comprasCerradas')).map(Compra.desdeFila).toList();
  @override
  Future<int> iniciarCompra({int? planId, DateTime? fechaCompra, int? monedaId}) async => _int(await _llamar(
      'iniciarCompra', {'planId': planId, 'fecha': fechaCompra?.toIso8601String(), 'monedaId': monedaId}));
  @override
  Future<void> cambiarFechaCompra(int compraId, DateTime nueva) =>
      _llamar('cambiarFechaCompra', {'compraId': compraId, 'fecha': nueva.toIso8601String()});
  @override
  Future<void> cambiarMonedaCompra(int compraId, int monedaId) =>
      _llamar('cambiarMonedaCompra', {'compraId': compraId, 'monedaId': monedaId});
  @override
  Future<void> cancelarCompra(int compraId) => _llamar('cancelarCompra', {'compraId': compraId});
  @override
  Future<void> archivarCompra(int compraId, bool archivada) =>
      _llamar('archivarCompra', {'compraId': compraId, 'archivada': archivada});
  @override
  Future<List<Item>> itemsCompra(int compraId) async =>
      _filas(await _llamar('itemsCompra', {'compraId': compraId})).map(Item.desdeFila).toList();
  @override
  Future<int> agregarACompra(int compraId, Iterable<int> productoIds) async =>
      _int(await _llamar('agregarACompra', {'compraId': compraId, 'productoIds': productoIds.toList()}));
  @override
  Future<void> marcarComprado(int itemId, bool comprado) =>
      _llamar('marcarComprado', {'itemId': itemId, 'comprado': comprado});
  @override
  Future<void> cambiarPrecio(int itemId, double? precio) =>
      _llamar('cambiarPrecio', {'itemId': itemId, 'precio': precio});
  @override
  Future<void> cambiarCantidadCompra(int itemId, double cantidad) =>
      _llamar('cambiarCantidadCompra', {'itemId': itemId, 'cantidad': cantidad});
  @override
  Future<void> cambiarTiendaCompra(int itemId, int? tiendaId) =>
      _llamar('cambiarTiendaCompra', {'itemId': itemId, 'tiendaId': tiendaId});
  @override
  Future<void> quitarDeCompra(int itemId) => _llamar('quitarDeCompra', {'itemId': itemId});
  @override
  Future<double> totalMarcado(int compraId) async =>
      ((await _llamar('totalMarcado', {'compraId': compraId})) as num).toDouble();
  @override
  Future<int> pendientes(int compraId) async => _int(await _llamar('pendientes', {'compraId': compraId}));
  @override
  Future<CierreCompra> cerrarCompra(int compraId, {bool pendientesAPlanNuevo = false}) async =>
      CierreCompra.desdeFila(_fila(await _llamar(
          'cerrarCompra', {'compraId': compraId, 'pendientesAPlanNuevo': pendientesAPlanNuevo}))!);

  // Sincronización
  @override
  Future<Map<String, dynamic>> exportar() async => (await _llamar('exportar') as Map).cast<String, dynamic>();
  @override
  Future<Map<String, int>> importar(Map<String, dynamic> paquete) async =>
      (await _llamar('importar', {'paquete': paquete}) as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()));
  @override
  Future<Map<String, dynamic>> sincronizar(Map<String, dynamic> paquete) async =>
      (await _llamar('sincronizar', {'paquete': paquete}) as Map).cast<String, dynamic>();
}
