// Servidor HTTP de ZerShopping: la API (POST /api/<método>, ver api.dart), GET /api/version y, si se le da
// una carpeta, la versión web. Lo usan la app de la Mac (para que el iPhone y el iPad sincronicen con ella)
// y el servidor aparte (servidor/bin). Por defecto escucha solo en 127.0.0.1: desde los otros equipos se entra
// por Tailscale («tailscale serve») o, si se pide, por la red local.
// Usa dart:io: no se importa en la versión web.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'almacen.dart';
import 'api.dart';

const _tipos = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.ico': 'image/x-icon',
  '.svg': 'image/svg+xml',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
  '.map': 'application/json',
  '.bin': 'application/octet-stream',
  '.frag': 'application/octet-stream',
};

class ServidorZer {
  final Almacen almacen;
  final String? dirWeb;
  final void Function(String) registro;
  /// Se llama después de cada método que funcionó (por ejemplo, para que la app de la Mac recargue sus pantallas
  /// cuando el iPhone le sumó datos al sincronizar).
  final void Function(String metodo, Object? resultado)? despues;
  late final HttpServer _http;
  Future<void> _cola = Future.value();

  /// Aviso para los iPhone/iPad (GET /api/aviso): cambia cuando la Mac pide «Enviar a los equipos» o cuando un
  /// equipo le sumó datos. Los equipos lo consultan cada pocos segundos y, si cambió, sincronizan.
  int aviso = DateTime.now().millisecondsSinceEpoch;
  void avisarEquipos() => aviso++;

  ServidorZer(this.almacen, {this.dirWeb, this.registro = print, this.despues});

  int get puerto => _http.port;

  Future<void> iniciar({int puerto = 3003, Object? direccion}) async {
    _http = await HttpServer.bind(direccion ?? InternetAddress.loopbackIPv4, puerto);
    _http.autoCompress = true;
    _http.listen(_atender);
  }

  Future<void> detener() => _http.close(force: true);

  /// Las operaciones se hacen de a una (así «una sola compra abierta» no se pisa entre dos equipos).
  Future<T> _enOrden<T>(Future<T> Function() f) {
    final r = _cola.then((_) => f());
    _cola = r.then((_) {}, onError: (_) {});
    return r;
  }

  Future<void> _atender(HttpRequest req) async {
    final res = req.response;
    try {
      // Permite usar la versión web servida desde otro lugar (por ejemplo «flutter run -d chrome»).
      res.headers.set('Access-Control-Allow-Origin', '*');
      res.headers.set('Access-Control-Allow-Headers', 'Content-Type, X-Origen');
      res.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      final ruta = req.uri.path;
      if (req.method == 'OPTIONS') {
        res.statusCode = HttpStatus.noContent;
      } else if (ruta == '/api/version') {
        _json(res, 200, {'app': 'ZerCompras', 'version': versionZer});
      } else if (ruta == '/api/aviso') {
        _json(res, 200, {'aviso': aviso});
      } else if (ruta.startsWith('/api/')) {
        await _api(req, ruta.substring(5));
      } else if (req.method == 'GET' || req.method == 'HEAD') {
        await _archivo(req, ruta);
      } else {
        res.statusCode = HttpStatus.methodNotAllowed;
      }
    } catch (e, st) {
      registro('ERROR ${req.method} ${req.uri.path}: $e\n$st');
      try {
        _json(res, 500, {'error': 'Error interno del servidor.'});
      } catch (_) {}
    } finally {
      await res.close();
    }
  }

  void _json(HttpResponse res, int codigo, Object? cuerpo) {
    res.statusCode = codigo;
    res.headers.contentType = ContentType.json;
    res.headers.set('Cache-Control', 'no-store');
    res.add(utf8.encode(jsonEncode(cuerpo)));
  }

  Future<void> _api(HttpRequest req, String metodo) async {
    if (req.method != 'POST') {
      _json(req.response, 405, {'error': 'Usá POST.'});
      return;
    }
    Map<String, dynamic> args;
    try {
      final texto = await utf8.decodeStream(req);
      args = texto.trim().isEmpty ? {} : (jsonDecode(texto) as Map).cast<String, dynamic>();
    } catch (_) {
      _json(req.response, 400, {'error': 'Pedido mal formado.'});
      return;
    }
    try {
      // El equipo que manda el pedido (X-Origen) queda como origen de lo que se cree.
      final origen = (req.headers.value('X-Origen') ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '');
      final r = await _enOrden(() {
        final anterior = almacen.origen;
        almacen.origen = origen.length > 20 ? origen.substring(0, 20) : origen;
        return ejecutar(almacen, metodo, args).whenComplete(() => almacen.origen = anterior);
      });
      _json(req.response, 200, {'resultado': r});
      // Un equipo le sumó datos a la Mac: que los demás también los traigan.
      if (metodo == 'sincronizar' && r is Map && (((r['agregados'] as Map?)?['total'] as num?) ?? 0) != 0) aviso++;
      despues?.call(metodo, r);
    } on ErrorZer catch (e) {
      _json(req.response, 400, {'error': e.mensaje});
    } on TypeError catch (e) {
      registro('Argumentos inválidos en $metodo: $e');
      _json(req.response, 400, {'error': 'Datos inválidos para $metodo.'});
    }
  }

  Future<void> _archivo(HttpRequest req, String ruta) async {
    final res = req.response;
    final raiz = dirWeb;
    if (raiz == null || !Directory(raiz).existsSync()) {
      res.statusCode = 404;
      res.headers.contentType = ContentType.text;
      res.write('ZerShopping $versionZer: servidor central funcionando (sin versión web instalada).');
      return;
    }
    final base = p.canonicalize(raiz);
    var destino = p.canonicalize(p.join(base, ruta.replaceFirst(RegExp(r'^/+'), '')));
    if (!p.isWithin(base, destino) && destino != base) {
      res.statusCode = 403;
      return;
    }
    var f = File(destino);
    if (destino == base || !f.existsSync()) {
      // Rutas de la app (o la raíz): index.html
      destino = p.join(base, 'index.html');
      f = File(destino);
      if (!f.existsSync()) {
        res.statusCode = 404;
        return;
      }
    }
    final ext = p.extension(destino).toLowerCase();
    res.headers.set('Content-Type', _tipos[ext] ?? 'application/octet-stream');
    // index.html y el service worker siempre se revisan, para que la versión nueva llegue enseguida.
    final nombre = p.basename(destino);
    res.headers.set('Cache-Control',
        nombre == 'index.html' || nombre == 'flutter_service_worker.js' || nombre == 'version.json'
            ? 'no-cache'
            : 'public, max-age=3600');
    if (req.method == 'HEAD') return;
    await res.addStream(f.openRead());
  }
}
