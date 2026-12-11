// Arranque del servidor central de ZerShopping.
//   zercompras-servidor [--puerto 3003] [--datos /var/lib/zercompras] [--web /opt/zercompras/web]
// También lee las variables PUERTO, DATOS y WEB. La base queda en <datos>/zercompras.db.

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zercompras_nucleo/zercompras_nucleo.dart';
import 'package:zercompras_servidor/servidor.dart';

String? _opcion(List<String> args, String nombre) {
  final i = args.indexOf('--$nombre');
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final puerto = int.parse(_opcion(args, 'puerto') ?? env['PUERTO'] ?? '3003');
  final datos = _opcion(args, 'datos') ?? env['DATOS'] ?? p.join(Directory.current.path, 'datos');
  final web = _opcion(args, 'web') ?? env['WEB'] ?? p.join(p.dirname(Platform.resolvedExecutable), 'web');

  Directory(datos).createSync(recursive: true);
  sqfliteFfiInit();
  final ruta = p.join(datos, 'zercompras.db');
  final almacen = await Repositorio.abrir(fabrica: databaseFactoryFfiNoIsolate, ruta: ruta);

  final servidor = ServidorZer(almacen, dirWeb: web);
  await servidor.iniciar(puerto: puerto);
  print('ZerShopping $versionZer — http://127.0.0.1:${servidor.puerto}  base: $ruta  web: $web');

  Future<void> salir(ProcessSignal s) async {
    print('Cerrando ($s)…');
    await servidor.detener();
    await almacen.cerrar();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(salir);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(salir);
}
