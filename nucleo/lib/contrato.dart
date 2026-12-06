// Corredor del contrato (contrato/casos.json) en Dart. Su gemelo en Swift es
// ZerCompras-iOS/Contrato/Contrato.swift: los dos tienen que entender el mismo formato.
//
// Formato de un paso:
//   {"llamar": "<método de la API>", "args": {...}, "guardar": "var", "espera": {...}}
//   {"definir": "var", "como": <referencia>}
//   {"origen": "ipad"}               desde acá, lo nuevo se ingresa «en el iPad» (almacen.origen)
// Referencias (en args, en «como» y en los valores esperados):
//   "$var" o "$var.campo"           lo guardado antes (si es una fila, su "id")
//   {"$producto": "Papas"}          id del producto (también $tipo, $tienda, $plan activo; $moneda por código)
//   {"$itemPlan": ["$plan", "Papas"]}, {"$itemCompra": ["$compra", "Papas"]}  id del renglón
// Esperas: de (mirar solo esa parte del resultado: "tipos" de exportar, "paquete.tiendas"…), valor, nulo, error (texto que debe contener el mensaje), largo, nombres (en orden),
//   orden (aparecen en ese orden relativo), contiene, noContiene, campos (en una fila),
//   buscar + campos (la fila con ese nombre/producto), primero (campos de la primera fila).
//   En campos: "*" = no nulo; "~texto" = empieza con texto; números con tolerancia 1e-6.

import 'almacen.dart';
import 'api.dart';
import 'formato.dart';

class FalloContrato {
  final String caso;
  final int paso;
  final String detalle;
  FalloContrato(this.caso, this.paso, this.detalle);
  @override
  String toString() => '«$caso» paso ${paso + 1}: $detalle';
}

final _refSimple = RegExp(r'^\$([A-Za-z_]\w*)(?:\.(\w+))?$');

String? _nombreDe(Object? fila) {
  if (fila is! Map) return null;
  return (fila['nombre'] ?? fila['producto']) as String?;
}

bool _iguales(Object? a, Object? b) {
  if (a is num && b is num) return (a - b).abs() < 1e-6;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_iguales(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

class _Corredor {
  final Almacen almacen;
  final Map<String, Object?> vars = {};
  _Corredor(this.almacen);

  Future<Object?> _api(String metodo, [Map<String, dynamic> args = const {}]) => ejecutar(almacen, metodo, args);

  Future<int> _idPorNombre(String metodo, String nombre, {String campo = 'nombre', Map<String, dynamic>? args}) async {
    final filas = (await _api(metodo, args ?? const {})) as List;
    for (final f in filas) {
      if ((f as Map)[campo] == nombre) return f['id'] as int;
    }
    throw StateError('No encontré «$nombre» en $metodo');
  }

  Future<Object?> resolver(Object? v) async {
    if (v is String) {
      final m = _refSimple.firstMatch(v);
      if (m == null) return v;
      if (!vars.containsKey(m.group(1))) throw StateError('Variable sin definir: ${m.group(1)}');
      var x = vars[m.group(1)];
      if (m.group(2) != null) return (x as Map)[m.group(2)];
      if (x is Map) x = x['id'];
      return x;
    }
    if (v is List) return [for (final e in v) await resolver(e)];
    if (v is Map) {
      if (v.length == 1) {
        final k = v.keys.first as String;
        final arg = v.values.first;
        switch (k) {
          case r'$producto':
            return _idPorNombre('productos', arg as String);
          case r'$tipo':
            return _idPorNombre('tipos', arg as String);
          case r'$tienda':
            return _idPorNombre('tiendas', arg as String);
          case r'$plan':
            return _idPorNombre('planesActivos', arg as String);
          case r'$moneda':
            return _idPorNombre('monedas', arg as String, campo: 'codigo');
          case r'$itemPlan':
            final l = arg as List;
            return _idPorNombre('itemsPlan', l[1] as String, campo: 'producto', args: {'planId': await resolver(l[0])});
          case r'$itemCompra':
            final l = arg as List;
            return _idPorNombre('itemsCompra', l[1] as String,
                campo: 'producto', args: {'compraId': await resolver(l[0])});
        }
      }
      return {for (final e in v.entries) e.key as String: await resolver(e.value)};
    }
    return v;
  }

  Future<String?> _campos(Object? fila, Map campos) async {
    if (fila is! Map) return 'se esperaba una fila y llegó $fila';
    for (final e in campos.entries) {
      final real = fila[e.key];
      final esperado = e.value;
      if (esperado == '*') {
        if (real == null) return '«${e.key}» debía tener valor';
      } else if (esperado is String && esperado.startsWith('~')) {
        if (real is! String || !real.startsWith(esperado.substring(1))) {
          return '«${e.key}» = $real, debía empezar con «${esperado.substring(1)}»';
        }
      } else {
        final r = await resolver(esperado);
        if (!_iguales(real, r)) return '«${e.key}» = $real, se esperaba $r';
      }
    }
    return null;
  }

  Future<String?> verificar(Object? r, Map espera) async {
    if (espera.containsKey('de')) {
      for (final clave in (espera['de'] as String).split('.')) {
        if (r is! Map || !r.containsKey(clave)) return 'el resultado no tiene «${espera['de']}»';
        r = r[clave];
      }
    }
    if (espera.containsKey('valor')) {
      final v = await resolver(espera['valor']);
      if (!_iguales(r, v)) return 'resultado $r, se esperaba $v';
    }
    if (espera['nulo'] == true && r != null) return 'se esperaba nulo y llegó $r';
    if (espera.containsKey('largo') && (r as List).length != espera['largo']) {
      return 'largo ${r.length}, se esperaba ${espera['largo']}';
    }
    if (espera.containsKey('nombres')) {
      final n = [for (final f in r as List) _nombreDe(f)];
      if (!_iguales(n, espera['nombres'])) return 'nombres $n, se esperaba ${espera['nombres']}';
    }
    final nombres = r is List ? [for (final f in r) _nombreDe(f)] : const <String?>[];
    if (espera.containsKey('orden')) {
      var desde = -1;
      for (final x in espera['orden'] as List) {
        final i = nombres.indexOf(x as String);
        if (i <= desde) return 'orden incorrecto: «$x» en $nombres';
        desde = i;
      }
    }
    for (final x in (espera['contiene'] as List?) ?? const []) {
      if (!nombres.contains(x)) return 'falta «$x» en $nombres';
    }
    for (final x in (espera['noContiene'] as List?) ?? const []) {
      if (nombres.contains(x)) return 'sobra «$x» en $nombres';
    }
    if (espera.containsKey('buscar')) {
      final fila = (r as List).cast<Object?>().where((f) => _nombreDe(f) == espera['buscar']).firstOrNull;
      if (fila == null) return 'no está «${espera['buscar']}» en $nombres';
      return _campos(fila, espera['campos'] as Map);
    }
    if (espera.containsKey('primero')) {
      if (r is! List || r.isEmpty) return 'lista vacía';
      return _campos(r.first, espera['primero'] as Map);
    }
    if (espera.containsKey('campos')) return _campos(r, espera['campos'] as Map);
    return null;
  }
}

/// Corre los formatos del contrato. Devuelve los fallos (vacío si todo está bien).
List<String> correrFormatos(Map<String, dynamic> contrato) {
  final fallos = <String>[];
  for (final c in (contrato['formatos'] as List).cast<Map<String, dynamic>>()) {
    final a = c['args'] as List;
    double n(int i) => (a[i] as num).toDouble();
    final Object? r = switch (c['f']) {
      'fecha' => fecha(DateTime.parse(a[0] as String)),
      'numeroCompra' => numeroCompra((a[0] as num).toInt()),
      'monto' => monto(n(0)),
      'montoConMoneda' => montoConMoneda(n(0), a[1] as String),
      'cantidad' => cantidad(n(0)),
      'cantidadConUnidad' => cantidadConUnidad(n(0), a[1] as String),
      'leerNumero' => leerNumero(a[0] as String),
      'sinAcentos' => sinAcentos(a[0] as String),
      'compararTexto' => compararTexto(a[0] as String, a[1] as String).sign,
      _ => 'función desconocida',
    };
    if (!_iguales(r, c['sale'])) fallos.add('formato ${c['f']}(${a.join(', ')}) = $r, se esperaba ${c['sale']}');
  }
  return fallos;
}

/// Corre todos los casos sobre [almacen] (una base nueva). Devuelve los fallos (vacío si todo está bien).
Future<List<FalloContrato>> correrCasos(Almacen almacen, Map<String, dynamic> contrato) async {
  final c = _Corredor(almacen);
  final fallos = <FalloContrato>[];
  for (final caso in (contrato['casos'] as List).cast<Map<String, dynamic>>()) {
    final nombre = caso['nombre'] as String;
    final pasos = (caso['pasos'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < pasos.length; i++) {
      final p = pasos[i];
      try {
        if (p.containsKey('origen')) {
          almacen.origen = p['origen'] as String;
          continue;
        }
        if (p.containsKey('definir')) {
          c.vars[p['definir'] as String] = await c.resolver(p['como']);
          continue;
        }
        final metodo = p['llamar'] as String;
        final args = ((await c.resolver(p['args'] ?? <String, dynamic>{})) as Map).cast<String, dynamic>();
        final espera = (p['espera'] as Map?) ?? const {};
        Object? r;
        try {
          r = await ejecutar(almacen, metodo, args);
        } on ErrorZer catch (e) {
          if (espera['error'] is String && e.mensaje.contains(espera['error'] as String)) continue;
          fallos.add(FalloContrato(nombre, i, '$metodo falló: ${e.mensaje}'));
          continue;
        }
        if (espera.containsKey('error')) {
          fallos.add(FalloContrato(nombre, i, '$metodo debía fallar con «${espera['error']}» y devolvió $r'));
          continue;
        }
        if (p['guardar'] != null) c.vars[p['guardar'] as String] = r;
        final f = await c.verificar(r, espera);
        if (f != null) fallos.add(FalloContrato(nombre, i, '$metodo: $f'));
      } catch (e) {
        fallos.add(FalloContrato(nombre, i, 'error del corredor: $e'));
      }
    }
  }
  return fallos;
}
