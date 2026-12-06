// Contrato compartido con la app iOS (contrato/casos.json) a través del servidor central:
// cliente HTTP de Dart → servidor → base SQLite. Correr con:  cd servidor && dart test

import 'dart:convert';
import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';
import 'package:zercompras_nucleo/contrato.dart';
import 'package:zercompras_nucleo/zercompras_nucleo.dart';
import 'package:zercompras_servidor/servidor.dart';

void main() {
  sqfliteFfiInit();
  final contrato = jsonDecode(File('../contrato/casos.json').readAsStringSync()) as Map<String, dynamic>;

  test('casos del contrato (por el servidor)', () async {
    final base = await Repositorio.abrir(fabrica: databaseFactoryFfiNoIsolate, ruta: inMemoryDatabasePath);
    final servidor = ServidorZer(base, registro: (_) {});
    await servidor.iniciar(puerto: 0);
    final remoto = RepositorioRemoto(Uri.parse('http://127.0.0.1:${servidor.puerto}/'));
    final fallos = await correrCasos(remoto, contrato);
    await remoto.cerrar();
    await servidor.detener();
    await base.cerrar();
    expect(fallos.map((f) => f.toString()), isEmpty);
  });
}
