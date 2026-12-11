// Base de este equipo (iPhone, iPad, Android, Mac): SQLite con sqflite. En la Mac, además, el «punto de
// encuentro»: un pequeño servidor para que el iPhone y el iPad sincronicen con ella mientras la app está abierta.
import 'dart:io';

import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:zercompras_nucleo/almacen.dart';
import 'package:zercompras_nucleo/repositorio_sqlite.dart';
import 'package:zercompras_nucleo/servidor_http.dart';

const bool hayBaseLocal = true;

Future<Almacen> abrirBaseLocal() => Repositorio.abrir(fabrica: databaseFactory);

/// Puerto en el que la Mac espera las sincronizaciones.
const int puertoMac = 3003;

ServidorZer? _servidor;

/// Abre el punto de encuentro en la Mac (todas las interfaces, puerto 3003). Devuelve la dirección para escribir
/// en el iPhone/iPad, o lanza ErrorZer si no se pudo (por ejemplo, el puerto ya está en uso).
Future<String> iniciarPuntoDeEncuentro(Almacen almacen, {void Function()? alRecibirDatos}) async {
  if (_servidor != null) return direccionDeEstaMac();
  final s = ServidorZer(
    almacen,
    registro: (m) => stderr.writeln(m),
    despues: (metodo, r) {
      // Si un iPhone/iPad le sumó datos a la Mac, se recargan las pantallas.
      if (metodo == 'sincronizar' && r is Map && ((r['agregados'] as Map?)?['total'] ?? 0) != 0) alRecibirDatos?.call();
    },
  );
  try {
    await s.iniciar(puerto: puertoMac, direccion: InternetAddress.anyIPv4);
  } on SocketException catch (e) {
    throw ErrorZer('No se pudo abrir el puerto $puertoMac para sincronizar (${e.osError?.message ?? e.message}). '
        '¿Hay otra copia de ZerShopping abierta?');
  }
  _servidor = s;
  return direccionDeEstaMac();
}

/// Pide a los iPhone/iPad con ZerShopping abierta que sincronicen ya (cambia el aviso del punto de encuentro).
bool avisarEquipos() {
  _servidor?.avisarEquipos();
  return _servidor != null;
}

/// «nombre-de-la-mac.local» (lo que se escribe en el iPhone/iPad estando en la misma red Wi-Fi).
String direccionDeEstaMac() {
  var h = Platform.localHostname;
  if (!h.contains('.')) h = '$h.local';
  return h.toLowerCase();
}
