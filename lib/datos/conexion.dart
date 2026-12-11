// Los datos de este equipo y la sincronización con la Mac.
// Cada equipo trabaja con su propia base. La Mac (con ZerShopping abierta) es el punto de encuentro: el iPhone y el
// iPad le mandan lo que ella no tiene y se traen lo que les falta («Sincronizar»). Solo se suma; no se pisa ni se
// borra nada. Gemelo en Swift: ZerCompras-iOS/ZerCompras/Vistas/Conexion.swift.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zercompras_nucleo/almacen.dart';
import 'package:zercompras_nucleo/remoto.dart';

import 'local_web.dart' if (dart.library.io) 'local_io.dart';

/// Resultado de sincronizar: cuántos datos se sumaron en este equipo y cuántos en la Mac.
typedef ResultadoSincronizacion = ({int aca, int enMac});

class Conexion {
  Conexion._();

  static const _claveMac = 'direccion_mac';
  static const _claveUltima = 'ultima_sincronizacion';

  /// Almacén en uso (la base de este equipo).
  static late Almacen actual;

  /// Avisa a la app que cambiaron los datos (para recargar las pantallas).
  static final ValueNotifier<int> cambios = ValueNotifier(0);

  /// true en la app de la Mac: ella recibe las sincronizaciones de los otros equipos.
  static bool get esMac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// En la Mac: dirección que se escribe en el iPhone/iPad («mi-mac.local»), o el error si no se pudo abrir.
  static String? direccionPuntoDeEncuentro;
  static String? errorPuntoDeEncuentro;

  /// «mac», «iphone», «ipad», «android», «android-tablet», «web»… Queda guardado en cada dato que se ingresa acá.
  static String origenDeEsteEquipo() {
    if (kIsWeb) return 'web';
    bool tablet() {
      final vistas = WidgetsBinding.instance.platformDispatcher.views;
      if (vistas.isEmpty) return false;
      final v = vistas.first;
      return (v.physicalSize / v.devicePixelRatio).shortestSide >= 600;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS => 'mac',
      TargetPlatform.iOS => tablet() ? 'ipad' : 'iphone',
      TargetPlatform.android => tablet() ? 'android-tablet' : 'android',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => '',
    };
  }

  /// Abre la base de este equipo y, en la Mac, el punto de encuentro.
  static Future<void> abrir() async {
    final Almacen a = kIsWeb
        ? RepositorioRemoto(Uri(scheme: Uri.base.scheme, host: Uri.base.host, port: Uri.base.port, path: '/'))
        : await abrirBaseLocal();
    a.origen = origenDeEsteEquipo();
    actual = a;
    if (esMac) {
      try {
        direccionPuntoDeEncuentro = await iniciarPuntoDeEncuentro(a, alRecibirDatos: () => cambios.value++);
        errorPuntoDeEncuentro = null;
      } on ErrorZer catch (e) {
        errorPuntoDeEncuentro = e.mensaje;
      }
    }
    cambios.value++;
  }

  /// Dirección de la Mac guardada en este equipo.
  static Future<Uri?> direccionMac() async =>
      RemotoMac.leer((await SharedPreferences.getInstance()).getString(_claveMac) ?? '');

  static Future<void> guardarDireccionMac(Uri? u) async {
    final prefs = await SharedPreferences.getInstance();
    if (u == null) {
      await prefs.remove(_claveMac);
    } else {
      await prefs.setString(_claveMac, u.toString());
    }
  }

  static Future<DateTime?> ultimaSincronizacion() async {
    final t = (await SharedPreferences.getInstance()).getString(_claveUltima);
    return t == null ? null : DateTime.tryParse(t);
  }

  /// En la Mac: pide a los iPhone/iPad con ZerShopping abierta que sincronicen ya. false si la Mac no recibe.
  static bool enviarALosEquipos() => avisarEquipos();

  // ---------------------------------------------------------------- sincronización automática (iPhone/iPad/Android)
  // Mientras la app está abierta, consulta a la Mac cada 5 s (GET /api/aviso, muy liviano) y sincroniza si la Mac
  // avisó («Enviar a los equipos» o datos nuevos de otro equipo); además, cada 30 s y al abrir la app.

  /// true en los equipos que sincronizan solos con la Mac (no en la Mac ni en la versión web).
  static bool get sincronizaSola => !kIsWeb && !esMac;

  /// Para avisar en pantalla cuando llegan datos solos («Llegaron 3 datos nuevos de la Mac.»).
  static void Function(String mensaje)? alLlegarDatos;

  static Timer? _reloj;
  static int? _ultimoAviso;
  static int _segundos = 0;
  static bool _ocupado = false;

  static void iniciarAutomatico() {
    if (!sincronizaSola) return;
    _reloj?.cancel();
    _segundos = 0;
    _tic(forzar: true);
    _reloj = Timer.periodic(const Duration(seconds: 5), (_) => _tic());
  }

  static void detenerAutomatico() {
    _reloj?.cancel();
    _reloj = null;
  }

  static Future<void> _tic({bool forzar = false}) async {
    if (_ocupado) return;
    _ocupado = true;
    RepositorioRemoto? mac;
    try {
      final u = await direccionMac();
      if (u == null) return;
      _segundos += 5;
      mac = RepositorioRemoto(u);
      final a = await mac.aviso();
      if (a == null) return;
      final avisoNuevo = _ultimoAviso != null && a != _ultimoAviso;
      _ultimoAviso = a;
      if (!forzar && !avisoNuevo && _segundos < 30) return;
      _segundos = 0;
      final r = await sincronizar(direccion: u, automatica: true);
      if (r.aca > 0) {
        alLlegarDatos?.call(r.aca == 1 ? 'Llegó 1 dato nuevo de la Mac.' : 'Llegaron ${r.aca} datos nuevos de la Mac.');
      }
    } catch (_) {
      // Sin Mac a la vista: se vuelve a intentar en el próximo turno, sin molestar.
    } finally {
      await mac?.cerrar();
      _ocupado = false;
    }
  }

  /// Manda a la Mac lo que ella no tiene y suma acá lo que falta. Devuelve cuánto se sumó de cada lado.
  /// [automatica]: si no llegó nada nuevo, las pantallas no se recargan (no se pierde lo que se está haciendo).
  static Future<ResultadoSincronizacion> sincronizar({Uri? direccion, bool automatica = false}) async {
    final u = direccion ?? await direccionMac();
    if (u == null) throw const ErrorZer('Falta la dirección de la Mac (Maestros → Sincronizar).');
    final mac = RepositorioRemoto(u, espera: const Duration(seconds: 40))..origen = actual.origen;
    try {
      try {
        await mac.probar();
      } on ErrorZer {
        throw ErrorZer('No responde la Mac (${u.host}). Revisá que ZerShopping esté abierta en la Mac y que este '
            'equipo esté en la misma red Wi-Fi (o con Tailscale encendido).');
      }
      final r = await mac.sincronizar(await actual.exportar());
      final aca = await actual.importar((r['paquete'] as Map).cast<String, dynamic>());
      final enMac = (((r['agregados'] as Map)['total'] as num?) ?? 0).toInt();
      await (await SharedPreferences.getInstance()).setString(_claveUltima, DateTime.now().toIso8601String());
      if (!automatica || (aca['total'] ?? 0) > 0) cambios.value++;
      return (aca: aca['total'] ?? 0, enMac: enMac);
    } finally {
      await mac.cerrar();
    }
  }
}

/// Lectura de la dirección de la Mac («mi-mac.local» → http://mi-mac.local:3003/).
class RemotoMac {
  static Uri? leer(String texto) => RepositorioRemoto.leerDireccionMac(texto);
}
