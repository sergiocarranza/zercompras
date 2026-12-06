// El mismo flujo de la app, pero a través del servidor central (HTTP + JSON).
// Correr con:  cd servidor && dart test

import 'dart:convert';
import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';
import 'package:zercompras_nucleo/zercompras_nucleo.dart';
import 'package:zercompras_servidor/servidor.dart';

void main() {
  sqfliteFfiInit();
  late Repositorio base;
  late ServidorZer servidor;
  late RepositorioRemoto remoto;
  late Directory web;

  setUp(() async {
    base = await Repositorio.abrir(fabrica: databaseFactoryFfiNoIsolate, ruta: inMemoryDatabasePath);
    web = await Directory.systemTemp.createTemp('zc-web');
    File('${web.path}/index.html').writeAsStringSync('<html>ZerCompras</html>');
    servidor = ServidorZer(base, dirWeb: web.path, registro: (_) {});
    await servidor.iniciar(puerto: 0);
    remoto = RepositorioRemoto(Uri.parse('http://127.0.0.1:${servidor.puerto}'));
  });

  tearDown(() async {
    await remoto.cerrar();
    await servidor.detener();
    await base.cerrar();
    await web.delete(recursive: true);
  });

  test('versión y dirección', () async {
    expect(await remoto.probar(), versionZer);
    expect(RepositorioRemoto.leerDireccion('tipocambio.ejemplo.ts.net:8443').toString(),
        'https://tipocambio.ejemplo.ts.net:8443/');
    expect(RepositorioRemoto.leerDireccion('  '), isNull);
  });

  test('flujo completo por el servidor', () async {
    final productos = await remoto.productos();
    expect(productos.map((p) => p.nombre), contains('Papel higiénico'));
    int id(String n) => productos.firstWhere((p) => p.nombre == n).id;
    final tienda = (await remoto.tiendas()).first.id;

    final plan = await remoto.crearPlan('Semana');
    expect(await remoto.agregarAPlan(plan, [id('Papas'), id('Cebolla')], tiendaId: tienda), 2);
    final papasPlan = (await remoto.itemsPlan(plan)).firstWhere((i) => i.producto == 'Papas');
    await remoto.cambiarCantidadPlan(papasPlan.id, 2.5);

    final usd = (await remoto.monedas()).firstWhere((m) => m.codigo == 'USD');
    final c = await remoto.iniciarCompra(planId: plan, monedaId: usd.id);
    await expectLater(remoto.iniciarCompra(), throwsA(isA<ErrorZer>()));
    await remoto.agregarACompra(c, [id('Plátano')]);
    final items = await remoto.itemsCompra(c);
    final papas = items.firstWhere((i) => i.producto == 'Papas');
    expect(papas.cantidad, 2.5);
    await remoto.marcarComprado(papas.id, true);
    await remoto.cambiarPrecio(papas.id, 3.25);
    await remoto.cambiarCantidadCompra(papas.id, 3);
    await remoto.cambiarFechaCompra(c, DateTime(2026, 12, 1));
    expect(await remoto.totalMarcado(c), 3.25);
    expect(await remoto.pendientes(c), 2);

    final abierta = (await remoto.compraAbierta())!;
    expect(abierta.monedaSimbolo, r'US$');
    expect(abierta.fecha, DateTime(2026, 12, 1));

    final cierre = await remoto.cerrarCompra(c, pendientesAPlanNuevo: true);
    expect(cierre.total, 3.25);
    expect(cierre.planNuevoId, isNotNull);
    final pend = await remoto.itemsPlan(cierre.planNuevoId!);
    expect(pend.map((i) => i.producto).toSet(), {'Cebolla', 'Plátano'});
    final cerradas = await remoto.comprasCerradas();
    expect(cerradas.single.cerrada, isNotNull);
    expect(cerradas.single.cantidadComprados, 1);

    // Lo hecho por el servidor está en la base
    expect((await base.compra(c))!.estado, 'cerrada');
  });

  test('errores de validación llegan como ErrorZer con su mensaje', () async {
    final tipo = (await remoto.tipos()).first.id;
    await expectLater(
        remoto.crearProducto('Papas', tipo, 'kg'),
        throwsA(isA<ErrorZer>().having((e) => e.mensaje, 'mensaje', contains('Ya existe'))));
    await expectLater(remoto.eliminarTipo(tipo), throwsA(isA<ErrorZer>()));
  });

  test('sin conexión: mensaje claro', () async {
    final apagado = RepositorioRemoto(Uri.parse('http://127.0.0.1:1/'), espera: const Duration(seconds: 2));
    await expectLater(apagado.tipos(), throwsA(isA<ErrorZer>()));
    await apagado.cerrar();
  });

  test('sirve la versión web y protege las rutas', () async {
    final cliente = HttpClient();
    Future<(int, String)> get(String ruta) async {
      final r = await (await cliente.get('127.0.0.1', servidor.puerto, ruta)).close();
      return (r.statusCode, await utf8.decodeStream(r));
    }

    expect(await get('/'), (200, '<html>ZerCompras</html>'));
    expect((await get('/planear')).$2, contains('ZerCompras'), reason: 'rutas de la app → index.html');
    expect((await get('/../../etc/passwd')).$2, isNot(contains('root:')));
    final (codigo, _) = await get('/api/tipos');
    expect(codigo, 405);
    cliente.close();
  });
}
