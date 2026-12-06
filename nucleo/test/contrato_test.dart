// Contrato compartido con la app iOS (contrato/casos.json) sobre la base SQLite de Dart.
// Correr con:  cd nucleo && dart test

import 'dart:convert';
import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';
import 'package:zercompras_nucleo/contrato.dart';
import 'package:zercompras_nucleo/zercompras_nucleo.dart';

void main() {
  sqfliteFfiInit();
  final contrato = jsonDecode(File('../contrato/casos.json').readAsStringSync()) as Map<String, dynamic>;

  test('formatos del contrato', () {
    expect(correrFormatos(contrato), isEmpty);
  });

  test('casos del contrato (base local)', () async {
    final repo = await Repositorio.abrir(fabrica: databaseFactoryFfiNoIsolate, ruta: inMemoryDatabasePath);
    final fallos = await correrCasos(repo, contrato);
    await repo.cerrar();
    expect(fallos.map((f) => f.toString()), isEmpty);
  });
}
