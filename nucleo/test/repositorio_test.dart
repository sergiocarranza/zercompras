// Pruebas de la base: flujo plan → compra → cierre (con pendientes a un plan nuevo).
// Correr con:  cd nucleo && dart test

import 'dart:io';

import 'package:test/test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zercompras_nucleo/zercompras_nucleo.dart';

void main() {
  sqfliteFfiInit();
  late Repositorio repo;

  setUp(() async {
    repo = await Repositorio.abrir(fabrica: databaseFactoryFfi, ruta: inMemoryDatabasePath);
  });
  tearDown(() => repo.cerrar());

  test('datos iniciales: tipos, productos y tiendas', () async {
    final tipos = (await repo.tipos()).map((t) => t.nombre).toList();
    expect(tipos, containsAll(['Limpieza', 'Tocador', 'Vegetales', 'Carnes', 'Frutas']));
    final productos = (await repo.productos()).map((p) => p.nombre).toList();
    expect(productos, containsAll(['Papas', 'Papel higiénico', 'Calabaza', 'Cebolla', 'Jabón']));
    expect(await repo.tiendas(), isNotEmpty);
  });

  test('maestros: no se repiten nombres y no se elimina un tipo con productos', () async {
    final tipoId = (await repo.tipos()).first.id;
    await expectLater(repo.crearProducto('papas', tipoId, 'kg'), throwsA(isA<ErrorZer>()));
    await expectLater(repo.eliminarTipo(tipoId), throwsA(isA<ErrorZer>()));
    final nuevo = await repo.crearTipo('Lácteos');
    await repo.eliminarTipo(nuevo);
    final tienda = await repo.crearTienda('Plaza Vea');
    await expectLater(repo.crearTienda('plaza vea'), throwsA(isA<ErrorZer>()));
    await repo.eliminarTienda(tienda);
  });

  test('planear, comprar y cerrar con pendientes a un plan nuevo', () async {
    final productos = await repo.productos();
    int id(String n) => productos.firstWhere((p) => p.nombre == n).id;
    final tienda = (await repo.tiendas()).first.id;

    // Dos planes activos a la vez
    final plan = await repo.crearPlan('Semana');
    await repo.crearPlan('Limpieza del mes');
    expect(await repo.agregarAPlan(plan, [id('Papas'), id('Cebolla'), id('Jabón')], tiendaId: tienda), 3);
    expect(await repo.agregarAPlan(plan, [id('Papas')]), 0, reason: 'no se duplica');
    final items = await repo.itemsPlan(plan);
    await repo.cambiarCantidadPlan(items.firstWhere((i) => i.producto == 'Papas').id, 2.5);
    await repo.quitarDePlan(items.firstWhere((i) => i.producto == 'Jabón').id);
    expect((await repo.planesActivos()).length, 2);

    // Comprar: se copia el plan y se agrega un producto no planeado
    final compraId = await repo.iniciarCompra(planId: plan);
    await expectLater(repo.iniciarCompra(), throwsA(isA<ErrorZer>()), reason: 'una sola compra abierta');
    await repo.agregarACompra(compraId, [id('Plátano')]);
    var enCompra = await repo.itemsCompra(compraId);
    expect(enCompra.length, 3);
    expect(enCompra.firstWhere((i) => i.producto == 'Papas').cantidad, 2.5);
    expect(enCompra.firstWhere((i) => i.producto == 'Plátano').planeado, isFalse);

    final papas = enCompra.firstWhere((i) => i.producto == 'Papas');
    final platano = enCompra.firstWhere((i) => i.producto == 'Plátano');
    final cebolla = enCompra.firstWhere((i) => i.producto == 'Cebolla');
    await repo.marcarComprado(papas.id, true);
    await repo.cambiarPrecio(papas.id, 7.50);
    await repo.marcarComprado(platano.id, true);
    await repo.cambiarPrecio(platano.id, 4.20);
    await repo.cambiarPrecio(cebolla.id, 99); // no comprada: no suma
    expect(await repo.totalMarcado(compraId), closeTo(11.70, 0.001));
    expect(await repo.pendientes(compraId), 1);

    final cierre = await repo.cerrarCompra(compraId, pendientesAPlanNuevo: true);
    expect(cierre.total, closeTo(11.70, 0.001));
    expect(cierre.planNuevoId, isNotNull);

    final cerrada = (await repo.compra(compraId))!;
    expect(cerrada.estado, 'cerrada');
    expect(cerrada.cerrada, isNotNull);
    expect(numeroCompra(cerrada.id), 'Compra # 0001');
    expect(await repo.compraAbierta(), isNull);

    // El plan usado queda ejecutado; el plan nuevo tiene la cebolla
    final activos = await repo.planesActivos();
    expect(activos.any((p) => p.id == plan), isFalse);
    final nuevo = activos.firstWhere((p) => p.id == cierre.planNuevoId);
    expect(nuevo.nombre, 'Pendientes de Compra # 0001');
    final pendientes = await repo.itemsPlan(nuevo.id);
    expect(pendientes.map((i) => i.producto), ['Cebolla']);
    expect(pendientes.first.tiendaId, tienda);

    expect((await repo.comprasCerradas()).length, 1);
    await expectLater(repo.cerrarCompra(compraId), throwsA(isA<ErrorZer>()));
  });

  test('un producto con historial se oculta en vez de borrarse', () async {
    final papas = (await repo.productos()).firstWhere((p) => p.nombre == 'Papas');
    final c = await repo.iniciarCompra();
    await repo.agregarACompra(c, [papas.id]);
    await repo.cerrarCompra(c);
    await repo.eliminarProducto(papas.id);
    expect((await repo.productos()).any((p) => p.nombre == 'Papas'), isFalse);
    final enHistorial = await repo.itemsCompra(c);
    expect(enHistorial.single.producto, 'Papas');
    // Volver a crearlo lo reactiva
    expect(await repo.crearProducto('Papas', papas.tipoId, 'kg'), papas.id);
  });

  test('monedas: predeterminada, compra en otra moneda y bajas protegidas', () async {
    final pen = (await repo.monedaPredeterminada())!;
    expect(pen.codigo, 'PEN');
    expect(pen.simbolo, 'S/');
    final usd = (await repo.monedas()).firstWhere((m) => m.codigo == 'USD');
    await expectLater(repo.crearMoneda('usd', 'Otro', 'X'), throwsA(isA<ErrorZer>()));
    await expectLater(repo.eliminarMoneda(pen.id), throwsA(isA<ErrorZer>()));

    final c = await repo.iniciarCompra();
    expect((await repo.compra(c))!.monedaCodigo, 'PEN');
    await repo.cambiarMonedaCompra(c, usd.id);
    expect((await repo.compra(c))!.monedaSimbolo, r'US$');
    await repo.cerrarCompra(c);
    await expectLater(repo.eliminarMoneda(usd.id), throwsA(isA<ErrorZer>()));

    final eur = await repo.crearMoneda('eur', 'Euro', '€', predeterminada: true);
    expect((await repo.monedaPredeterminada())!.id, eur);
    expect((await repo.monedas()).where((m) => m.predeterminada).length, 1);
    await repo.marcarPredeterminada(pen.id);
    await repo.eliminarMoneda(eur);
  });

  test('maestros en orden alfabético sin importar acentos ni mayúsculas', () async {
    final tipoId = (await repo.tipos()).first.id;
    await repo.crearProducto('ñame', tipoId, '');
    await repo.crearProducto('Ácido muriático', tipoId, '');
    await repo.crearProducto('arroz', tipoId, '');
    await repo.crearTipo('Ánforas');
    await repo.crearTienda('almacén');
    await repo.crearTienda('Ébano');

    List<String> nombres<T>(List<T> l, String Function(T) f) => l.map(f).toList();
    bool ordenada(List<String> l) {
      for (var i = 1; i < l.length; i++) {
        if (compararTexto(l[i - 1], l[i]) > 0) return false;
      }
      return true;
    }

    final tipos = nombres(await repo.tipos(), (t) => t.nombre);
    expect(tipos.first, 'Ánforas');
    expect(ordenada(tipos), isTrue);
    final tiendas = nombres(await repo.tiendas(), (t) => t.nombre);
    expect(tiendas, ['almacén', 'Ébano', 'Mercado', 'Supermercado']);
    expect(ordenada(nombres(await repo.monedas(), (m) => m.nombre)), isTrue);
    final delTipo = (await repo.productos()).where((p) => p.tipoId == tipoId).map((p) => p.nombre).toList();
    expect(ordenada(delTipo), isTrue);
    expect(delTipo.indexOf('Ácido muriático'), lessThan(delTipo.indexOf('arroz')));
    expect(delTipo.indexOf('ñame'), greaterThan(delTipo.indexOf('arroz')));
  });

  test('una base de la versión 1 se actualiza: monedas y compras en soles', () async {
    final dir = await Directory.systemTemp.createTemp('zercompras');
    final ruta = '${dir.path}/v1.db';
    final v1 = await databaseFactoryFfi.openDatabase(ruta,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => Repositorio.crearVersion1ParaPruebas(db),
        ));
    await v1.insert('compras', {'fecha': DateTime.now().toIso8601String(), 'estado': 'cerrada', 'total': 10});
    await v1.close();

    final nuevo = await Repositorio.abrir(fabrica: databaseFactoryFfi, ruta: ruta);
    expect((await nuevo.monedas()).length, 3);
    // Versión 5: maestro de unidades; las de los productos pasan a la abreviatura del maestro.
    expect([for (final u in await nuevo.unidades()) u.abreviatura], ['Bag', 'g', 'Kg', 'Paq', 'und']);
    // Versión 6: compras archivadas; las que ya estaban quedan sin archivar.
    expect((await nuevo.comprasCerradas()).map((c) => c.archivada), everyElement(isFalse));
    expect((await nuevo.productos()).firstWhere((p) => p.nombre == 'Papas').unidad, 'Kg');
    final cerradas = await nuevo.comprasCerradas();
    expect(cerradas.single.monedaCodigo, 'PEN');
    await nuevo.cerrar();
    await dir.delete(recursive: true);
  });

  test('formatos', () {
    expect(fecha(DateTime(2026, 12, 5)), '05/12/2026');
    expect(monto(1234.5), '1,234.50');
    expect(cantidad(2), '2');
    expect(cantidad(1.5), '1.5');
    expect(leerNumero('1,5'), 1.5);
    expect(leerNumero('1.234,50'), 1234.5);
    expect(leerNumero('abc'), isNull);
    expect(sinAcentos('Ñandú Ácido'), 'nandu acido');
    expect(montoConMoneda(5, r'US$'), r'US$ 5.00');
  });
}
