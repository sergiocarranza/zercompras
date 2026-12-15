// Base SQLite de ZerShopping: esquema, datos iniciales, migraciones, consultas y sincronización.
// La usan la app (con sqflite) y el servidor (con sqflite_common_ffi). Gemelo en Swift:
// ZerCompras-iOS/ZerCompras/Nucleo/BaseLocal.swift (mismo esquema, reglas y mensajes; ver contrato/).

import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite_common/sqlite_api.dart';

import 'almacen.dart';
import 'formato.dart';
import 'modelos.dart';

int? _entero(List<Map<String, Object?>> filas) {
  if (filas.isEmpty || filas.first.isEmpty) return null;
  final v = filas.first.values.first;
  return v is int ? v : (v as num?)?.toInt();
}

final _azar = Random.secure();

/// Identificador global de una fila (para sincronizar entre equipos): 32 letras hexadecimales.
String nuevoUid() => [for (var i = 0; i < 16; i++) _azar.nextInt(256).toRadixString(16).padLeft(2, '0')].join();

/// Identificador global de un maestro: sale del nombre (o código), así «Papas» es la misma fila en todos los
/// equipos aunque se haya creado por separado. Por ejemplo «producto:papel higienico», «moneda:pen».
String uidMaestro(String clase, String clave) => '$clase:${sinAcentos(clave)}';

/// Tablas que se sincronizan, en el orden en que se importan.
const tablasSincronizadas = [
  'tipos', 'tiendas', 'monedas', 'unidades', 'productos', 'planes', 'plan_items', 'compras', 'compra_items'
];

/// Las tablas que existían en la versión 3 del esquema (cuando se agregaron uid y origen).
const _tablasVersion3 = [
  'tipos', 'tiendas', 'monedas', 'productos', 'planes', 'plan_items', 'compras', 'compra_items'
];

/// Unidades iniciales: nombre y abreviatura.
const unidadesIniciales = [
  ['Kilo', 'Kg'], ['Gramos', 'g'], ['Unidad', 'und'], ['Paquete', 'Paq'], ['Bolsa', 'Bag']
];

class Repositorio implements Almacen {
  final Database db;
  Repositorio._(this.db);

  static const int versionEsquema = 7;

  /// Equipo donde se ingresan los datos nuevos: «mac», «iphone», «ipad», «android», «web»… («» = sin dato).
  @override
  String origen = '';

  /// Abre (o crea) la base. En pruebas se pasa otra [fabrica] y `inMemoryDatabasePath`.
  static Future<Repositorio> abrir({required DatabaseFactory fabrica, String? ruta}) async {
    final f = fabrica;
    final destino = ruta ?? p.join(await f.getDatabasesPath(), 'zercompras.db');
    final db = await f.openDatabase(
      destino,
      options: OpenDatabaseOptions(
        version: versionEsquema,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await _crearEsquema(db);
          await _cargarDatosIniciales(db);
          await _migrarA2(db);
          await _migrarA3(db);
          await _migrarA4(db);
          await _migrarA5(db);
          await _migrarA6(db);
          await _migrarA7(db);
        },
        onUpgrade: (db, anterior, nueva) async {
          if (anterior < 2) await _migrarA2(db);
          if (anterior < 3) await _migrarA3(db);
          if (anterior < 4) await _migrarA4(db);
          if (anterior < 5) await _migrarA5(db);
          if (anterior < 6) await _migrarA6(db);
          if (anterior < 7) await _migrarA7(db);
        },
      ),
    );
    return Repositorio._(db);
  }

  @override
  String get descripcion => 'Datos de este equipo';

  @override
  Future<void> cerrar() => db.close();

  // ---------------------------------------------------------------- esquema

  static Future<void> _crearEsquema(Database db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE tipos(
        id     INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL UNIQUE COLLATE NOCASE
      )''');
    b.execute('''
      CREATE TABLE tiendas(
        id     INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL UNIQUE COLLATE NOCASE
      )''');
    b.execute('''
      CREATE TABLE productos(
        id      INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre  TEXT NOT NULL UNIQUE COLLATE NOCASE,
        tipo_id INTEGER NOT NULL REFERENCES tipos(id),
        unidad  TEXT NOT NULL DEFAULT '',
        activo  INTEGER NOT NULL DEFAULT 1
      )''');
    b.execute('''
      CREATE TABLE planes(
        id     INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        creado TEXT NOT NULL,
        estado TEXT NOT NULL DEFAULT 'activo'
      )''');
    b.execute('''
      CREATE TABLE plan_items(
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id     INTEGER NOT NULL REFERENCES planes(id) ON DELETE CASCADE,
        producto_id INTEGER NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
        cantidad    REAL NOT NULL DEFAULT 1,
        tienda_id   INTEGER REFERENCES tiendas(id) ON DELETE SET NULL,
        UNIQUE(plan_id, producto_id)
      )''');
    b.execute('''
      CREATE TABLE compras(
        id      INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER REFERENCES planes(id) ON DELETE SET NULL,
        fecha   TEXT NOT NULL,
        estado  TEXT NOT NULL DEFAULT 'abierta',
        cerrada TEXT,
        total   REAL NOT NULL DEFAULT 0
      )''');
    b.execute('''
      CREATE TABLE compra_items(
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        compra_id   INTEGER NOT NULL REFERENCES compras(id) ON DELETE CASCADE,
        producto_id INTEGER NOT NULL REFERENCES productos(id),
        cantidad    REAL NOT NULL DEFAULT 1,
        tienda_id   INTEGER REFERENCES tiendas(id) ON DELETE SET NULL,
        precio      REAL,
        comprado    INTEGER NOT NULL DEFAULT 0,
        planeado    INTEGER NOT NULL DEFAULT 1,
        UNIQUE(compra_id, producto_id)
      )''');
    b.execute('CREATE INDEX ix_plan_items_plan ON plan_items(plan_id)');
    b.execute('CREATE INDEX ix_compra_items_compra ON compra_items(compra_id)');
    await b.commit(noResult: true);
  }

  static Future<void> _cargarDatosIniciales(Database db) async {
    const datos = <String, List<List<String>>>{
      'Vegetales': [
        ['Papas', 'kg'], ['Cebolla', 'kg'], ['Calabaza', 'kg'], ['Tomate', 'kg'],
        ['Zanahoria', 'kg'], ['Lechuga', 'und'], ['Ajo', 'und'],
      ],
      'Frutas': [
        ['Plátano', 'kg'], ['Manzana', 'kg'], ['Naranja', 'kg'], ['Limón', 'kg'], ['Palta', 'kg'],
      ],
      'Carnes': [
        ['Pollo', 'kg'], ['Carne molida', 'kg'], ['Bistec', 'kg'], ['Pescado', 'kg'],
      ],
      'Limpieza': [
        ['Detergente', 'und'], ['Lejía', 'und'], ['Lavavajillas', 'und'], ['Esponjas', 'und'],
        ['Bolsas de basura', 'und'],
      ],
      'Tocador': [
        ['Papel higiénico', 'paq'], ['Jabón', 'und'], ['Pasta dental', 'und'], ['Champú', 'und'],
        ['Desodorante', 'und'],
      ],
    };
    for (final tipo in datos.entries) {
      final tipoId = await db.insert('tipos', {'nombre': tipo.key});
      for (final pr in tipo.value) {
        await db.insert('productos', {'nombre': pr[0], 'tipo_id': tipoId, 'unidad': pr[1]});
      }
    }
    for (final t in ['Supermercado', 'Mercado']) {
      await db.insert('tiendas', {'nombre': t});
    }
  }

  /// Solo para pruebas: deja una base como la de la versión 1 (sin monedas).
  static Future<void> crearVersion1ParaPruebas(Database db) async {
    await _crearEsquema(db);
    await _cargarDatosIniciales(db);
  }

  /// Versión 2: maestro de monedas y moneda de cada compra.
  // Las migraciones se pueden repetir sin error: antes de agregar una tabla, columna o índice se fijan si ya está
  // (por si una actualización anterior quedó a medias).

  static Future<bool> _tieneColumna(DatabaseExecutor db, String tabla, String columna) async =>
      (await db.rawQuery('PRAGMA table_info($tabla)')).any((f) => f['name'] == columna);

  static Future<void> _agregarColumna(DatabaseExecutor db, String tabla, String columna, String definicion) async {
    if (!await _tieneColumna(db, tabla, columna)) {
      await db.execute('ALTER TABLE $tabla ADD COLUMN $columna $definicion');
    }
  }

  static Future<void> _migrarA2(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS monedas(
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        codigo         TEXT NOT NULL UNIQUE COLLATE NOCASE,
        nombre         TEXT NOT NULL,
        simbolo        TEXT NOT NULL,
        predeterminada INTEGER NOT NULL DEFAULT 0
      )''');
    final hayMonedas = (_entero(await db.rawQuery('SELECT COUNT(*) FROM monedas')) ?? 0) > 0;
    if (!hayMonedas) {
      await db.insert('monedas', {'codigo': 'PEN', 'nombre': 'Sol', 'simbolo': 'S/', 'predeterminada': 1});
      await db.insert('monedas', {'codigo': 'USD', 'nombre': 'Dólar estadounidense', 'simbolo': 'US\$'});
      await db.insert('monedas', {'codigo': 'ARS', 'nombre': 'Peso argentino', 'simbolo': '\$'});
    }
    final sol = _entero(await db.rawQuery('SELECT id FROM monedas ORDER BY predeterminada DESC, id LIMIT 1'));
    await _agregarColumna(db, 'compras', 'moneda_id', 'INTEGER REFERENCES monedas(id)');
    await db.rawUpdate('UPDATE compras SET moneda_id = ? WHERE moneda_id IS NULL', [sol]);
  }

  /// Versión 3: sincronización entre equipos. Cada fila tiene un identificador global (uid) y el equipo donde
  /// se ingresó (origen); cada compra, su número (que viaja con ella a los otros equipos).
  static Future<void> _migrarA3(DatabaseExecutor db) async {
    for (final t in _tablasVersion3) {
      await _agregarColumna(db, t, 'uid', 'TEXT');
      await _agregarColumna(db, t, 'origen', "TEXT NOT NULL DEFAULT ''");
    }
    await _agregarColumna(db, 'compras', 'numero', 'INTEGER');
    await db.execute('UPDATE compras SET numero = id WHERE numero IS NULL');
    const maestros = {'tipos': ('tipo', 'nombre'), 'tiendas': ('tienda', 'nombre'),
                      'productos': ('producto', 'nombre'), 'monedas': ('moneda', 'codigo')};
    for (final m in maestros.entries) {
      final filas = await db.rawQuery('SELECT id, ${m.value.$2} AS clave FROM ${m.key} WHERE uid IS NULL ORDER BY id');
      for (final f in filas) {
        final uid = await _uidLibre(db, m.key, uidMaestro(m.value.$1, f['clave'] as String));
        await db.rawUpdate('UPDATE ${m.key} SET uid = ? WHERE id = ?', [uid, f['id']]);
      }
    }
    for (final t in _tablasVersion3) {
      await db.execute('UPDATE $t SET uid = lower(hex(randomblob(16))) WHERE uid IS NULL');
      await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS ux_${t}_uid ON $t(uid)');
    }
  }

  /// Versión 4: descripción de cada producto del plan (marca, tamaño, «el de oferta»…). Pasa a la compra.
  static Future<void> _migrarA4(DatabaseExecutor db) async {
    for (final t in ['plan_items', 'compra_items']) {
      await _agregarColumna(db, t, 'descripcion', "TEXT NOT NULL DEFAULT ''");
    }
  }

  /// Versión 7 (v1.29.0): cuándo se archivó o desarchivó cada compra (UTC, con milisegundos), para sincronizarlo:
  /// entre dos equipos gana el cambio más reciente.
  static Future<void> _migrarA7(DatabaseExecutor db) async {
    await _agregarColumna(db, 'compras', 'archivada_cambio', 'TEXT');
  }

  /// Versión 6: compras archivadas (v1.24.0). Archivar solo las oculta del Historial; no se borra nada.
  static Future<void> _migrarA6(DatabaseExecutor db) async {
    await _agregarColumna(db, 'compras', 'archivada', 'INTEGER NOT NULL DEFAULT 0');
  }

  /// Versión 5: maestro de unidades. La unidad de cada producto se guarda como su abreviatura; las que ya
  /// estaban en uso y no son de las iniciales se agregan al maestro.
  static Future<void> _migrarA5(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS unidades(
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre      TEXT NOT NULL UNIQUE COLLATE NOCASE,
        abreviatura TEXT NOT NULL UNIQUE COLLATE NOCASE,
        uid         TEXT,
        origen      TEXT NOT NULL DEFAULT ''
      )''');
    await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS ux_unidades_uid ON unidades(uid)');
    for (final u in unidadesIniciales) {
      await db.rawInsert('INSERT OR IGNORE INTO unidades(nombre, abreviatura, uid) VALUES (?, ?, ?)',
          [u[0], u[1], uidMaestro('unidad', u[1])]);
    }
    final usadas = await db.rawQuery("SELECT DISTINCT unidad FROM productos WHERE trim(unidad) <> ''");
    for (final f in usadas) {
      final antes = f['unidad'] as String;
      final ahora = await _unidadDelMaestro(db, antes, '');
      if (ahora != antes) await db.update('productos', {'unidad': ahora}, where: 'unidad = ?', whereArgs: [antes]);
    }
  }

  /// La abreviatura del maestro que corresponde a [unidad] (por abreviatura o por nombre, sin distinguir
  /// mayúsculas). Si no está, se agrega al maestro con ese texto como nombre y abreviatura. «» queda «».
  static Future<String> _unidadDelMaestro(DatabaseExecutor db, String unidad, String origen) async {
    final u = unidad.trim();
    if (u.isEmpty) return '';
    final r = await db.rawQuery(
        'SELECT abreviatura FROM unidades WHERE abreviatura = ? OR nombre = ? ORDER BY abreviatura = ? DESC LIMIT 1',
        [u, u, u]);
    if (r.isNotEmpty) return r.first['abreviatura'] as String;
    await db.insert('unidades',
        {'nombre': u, 'abreviatura': u, 'uid': await _uidLibre(db, 'unidades', uidMaestro('unidad', u)), 'origen': origen});
    return u;
  }

  /// [base] si nadie lo usa en [tabla]; si no, [base] con un agregado al azar.
  static Future<String> _uidLibre(DatabaseExecutor db, String tabla, String base) async {
    final r = await db.rawQuery('SELECT 1 FROM $tabla WHERE uid = ?', [base]);
    return r.isEmpty ? base : '$base:${nuevoUid().substring(0, 6)}';
  }

  static String _ahora() => DateTime.now().toIso8601String();

  /// Momento en UTC con milisegundos («2026-12-15T02:40:00.123Z»), igual que en Swift: se compara como texto.
  static String _ahoraUtc() => '${DateTime.now().toUtc().toIso8601String().substring(0, 23)}Z';

  static String _limpio(String s, String que) {
    final t = s.trim();
    if (t.isEmpty) throw ErrorZer('Escribí el nombre $que.');
    return t;
  }

  Future<bool> _existe(String tabla, String nombre, {int? salvoId}) async {
    final r = await db.query(tabla,
        columns: ['id'],
        where: salvoId == null ? 'nombre = ?' : 'nombre = ? AND id <> ?',
        whereArgs: salvoId == null ? [nombre] : [nombre, salvoId]);
    return r.isNotEmpty;
  }

  // ---------------------------------------------------------------- tipos (categorías)

  @override
  Future<List<Tipo>> tipos() async =>
      (await db.query('tipos')).map(Tipo.desdeFila).toList()..sort((a, b) => compararTexto(a.nombre, b.nombre));

  @override
  Future<int> crearTipo(String nombre) async {
    final n = _limpio(nombre, 'de la categoría');
    if (await _existe('tipos', n)) throw ErrorZer('Ya existe la categoría «$n».');
    return db.insert('tipos', {'nombre': n, 'uid': await _uidLibre(db, 'tipos', uidMaestro('tipo', n)), 'origen': origen});
  }

  @override
  Future<void> renombrarTipo(int id, String nombre) async {
    final n = _limpio(nombre, 'de la categoría');
    if (await _existe('tipos', n, salvoId: id)) throw ErrorZer('Ya existe la categoría «$n».');
    await db.update('tipos', {'nombre': n}, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> eliminarTipo(int id) async {
    final usados = _entero(
            await db.rawQuery('SELECT COUNT(*) FROM productos WHERE tipo_id = ?', [id])) ??
        0;
    if (usados > 0) {
      throw ErrorZer('No se puede eliminar: hay $usados producto(s) de esta categoría. '
          'Cambiales la categoría o eliminalos primero.');
    }
    await db.delete('tipos', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------- tiendas

  @override
  Future<List<Tienda>> tiendas() async =>
      (await db.query('tiendas')).map(Tienda.desdeFila).toList()..sort((a, b) => compararTexto(a.nombre, b.nombre));

  @override
  Future<int> crearTienda(String nombre) async {
    final n = _limpio(nombre, 'de la tienda');
    if (await _existe('tiendas', n)) throw ErrorZer('Ya existe la tienda «$n».');
    return db.insert('tiendas',
        {'nombre': n, 'uid': await _uidLibre(db, 'tiendas', uidMaestro('tienda', n)), 'origen': origen});
  }

  @override
  Future<void> renombrarTienda(int id, String nombre) async {
    final n = _limpio(nombre, 'de la tienda');
    if (await _existe('tiendas', n, salvoId: id)) throw ErrorZer('Ya existe la tienda «$n».');
    await db.update('tiendas', {'nombre': n}, where: 'id = ?', whereArgs: [id]);
  }

  /// Los planes y compras que la usaban quedan sin tienda.
  @override
  Future<void> eliminarTienda(int id) => db.delete('tiendas', where: 'id = ?', whereArgs: [id]);

  // ---------------------------------------------------------------- productos

  @override
  Future<List<Producto>> productos() async {
    final filas = await db.rawQuery('''
      SELECT p.id, p.nombre, p.tipo_id, p.unidad, p.origen, t.nombre AS tipo_nombre
      FROM productos p JOIN tipos t ON t.id = p.tipo_id
      WHERE p.activo = 1''');
    return filas.map(Producto.desdeFila).toList()
      ..sort((a, b) {
        final t = compararTexto(a.tipoNombre, b.tipoNombre);
        return t != 0 ? t : compararTexto(a.nombre, b.nombre);
      });
  }

  @override
  Future<int> crearProducto(String nombre, int tipoId, String unidad) async {
    final n = _limpio(nombre, 'del producto');
    final previo = await db.query('productos',
        columns: ['id', 'activo'], where: 'nombre = ?', whereArgs: [n]);
    if (previo.isNotEmpty) {
      if (previo.first['activo'] == 1) throw ErrorZer('Ya existe el producto «$n».');
      // Estaba oculto (se había eliminado pero tenía historial): se reactiva.
      final id = previo.first['id'] as int;
      await db.update('productos',
          {'nombre': n, 'tipo_id': tipoId, 'unidad': await _unidadDelMaestro(db, unidad, origen), 'activo': 1},
          where: 'id = ?', whereArgs: [id]);
      return id;
    }
    return db.insert('productos', {
      'nombre': n,
      'tipo_id': tipoId,
      'unidad': await _unidadDelMaestro(db, unidad, origen),
      'uid': await _uidLibre(db, 'productos', uidMaestro('producto', n)),
      'origen': origen,
    });
  }

  @override
  Future<void> editarProducto(int id, String nombre, int tipoId, String unidad) async {
    final n = _limpio(nombre, 'del producto');
    if (await _existe('productos', n, salvoId: id)) throw ErrorZer('Ya existe el producto «$n».');
    await db.update('productos', {'nombre': n, 'tipo_id': tipoId, 'unidad': await _unidadDelMaestro(db, unidad, origen)},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Si el producto figura en compras ya registradas solo se oculta (para no perder el historial).
  @override
  Future<void> eliminarProducto(int id) async {
    final enCompras = _entero(
            await db.rawQuery('SELECT COUNT(*) FROM compra_items WHERE producto_id = ?', [id])) ??
        0;
    if (enCompras > 0) {
      await db.transaction((tx) async {
        await tx.update('productos', {'activo': 0}, where: 'id = ?', whereArgs: [id]);
        await tx.delete('plan_items', where: 'producto_id = ?', whereArgs: [id]);
      });
    } else {
      await db.delete('productos', where: 'id = ?', whereArgs: [id]);
    }
  }

  // ---------------------------------------------------------------- unidades

  @override
  Future<List<Unidad>> unidades() async =>
      (await db.query('unidades')).map(Unidad.desdeFila).toList()..sort((a, b) => compararTexto(a.nombre, b.nombre));

  Future<void> _validarUnidad(String nombre, String abreviatura, {int? salvoId}) async {
    if (nombre.isEmpty) throw const ErrorZer('Escribí el nombre de la unidad.');
    if (abreviatura.isEmpty) throw const ErrorZer('Escribí la abreviatura de la unidad (por ejemplo Kg).');
    final otra = salvoId == null ? '' : ' AND id <> $salvoId';
    if ((await db.rawQuery('SELECT 1 FROM unidades WHERE nombre = ?$otra', [nombre])).isNotEmpty) {
      throw ErrorZer('Ya existe la unidad «$nombre».');
    }
    if ((await db.rawQuery('SELECT 1 FROM unidades WHERE abreviatura = ?$otra', [abreviatura])).isNotEmpty) {
      throw ErrorZer('Ya existe una unidad con la abreviatura «$abreviatura».');
    }
  }

  @override
  Future<int> crearUnidad(String nombre, String abreviatura) async {
    final n = nombre.trim(), a = abreviatura.trim();
    await _validarUnidad(n, a);
    return db.insert('unidades',
        {'nombre': n, 'abreviatura': a, 'uid': await _uidLibre(db, 'unidades', uidMaestro('unidad', a)), 'origen': origen});
  }

  /// Si cambia la abreviatura, los productos que la usaban pasan a la nueva.
  @override
  Future<void> editarUnidad(int id, String nombre, String abreviatura) async {
    final n = nombre.trim(), a = abreviatura.trim();
    await _validarUnidad(n, a, salvoId: id);
    await db.transaction((tx) async {
      final antes = await tx.query('unidades', columns: ['abreviatura'], where: 'id = ?', whereArgs: [id]);
      await tx.update('unidades', {'nombre': n, 'abreviatura': a}, where: 'id = ?', whereArgs: [id]);
      if (antes.isNotEmpty) {
        await tx.rawUpdate('UPDATE productos SET unidad = ? WHERE unidad = ? COLLATE NOCASE',
            [a, antes.first['abreviatura']]);
      }
    });
  }

  @override
  Future<void> eliminarUnidad(int id) async {
    final usados = _entero(await db.rawQuery('''
        SELECT COUNT(*) FROM productos p JOIN unidades u ON p.unidad = u.abreviatura COLLATE NOCASE
        WHERE u.id = ?''', [id])) ?? 0;
    if (usados > 0) {
      throw ErrorZer('No se puede eliminar: hay $usados producto(s) con esta unidad. '
          'Cambiales la unidad o eliminalos primero.');
    }
    await db.delete('unidades', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------- monedas

  static int _ordenItems(Item a, Item b) {
    final t = compararTexto(a.tipo, b.tipo);
    return t != 0 ? t : compararTexto(a.producto, b.producto);
  }

  @override
  Future<List<Moneda>> monedas() async => (await db.query('monedas')).map(Moneda.desdeFila).toList()
    ..sort((a, b) => compararTexto(a.nombre, b.nombre));

  @override
  Future<Moneda?> monedaPredeterminada() async {
    final f = await db.query('monedas', orderBy: 'predeterminada DESC, id', limit: 1);
    return f.isEmpty ? null : Moneda.desdeFila(f.first);
  }

  Future<void> _validarMoneda(String codigo, String nombre, String simbolo, {int? salvoId}) async {
    if (codigo.isEmpty) throw const ErrorZer('Escribí el código de la moneda (por ejemplo PEN).');
    if (nombre.isEmpty) throw const ErrorZer('Escribí el nombre de la moneda.');
    if (simbolo.isEmpty) throw const ErrorZer('Escribí el símbolo de la moneda (por ejemplo S/).');
    final r = await db.query('monedas',
        columns: ['id'],
        where: salvoId == null ? 'codigo = ?' : 'codigo = ? AND id <> ?',
        whereArgs: salvoId == null ? [codigo] : [codigo, salvoId]);
    if (r.isNotEmpty) throw ErrorZer('Ya existe la moneda $codigo.');
  }

  @override
  Future<int> crearMoneda(String codigo, String nombre, String simbolo, {bool predeterminada = false}) async {
    final c = codigo.trim().toUpperCase(), n = nombre.trim(), s = simbolo.trim();
    await _validarMoneda(c, n, s);
    return db.transaction((tx) async {
      if (predeterminada) await tx.update('monedas', {'predeterminada': 0});
      return tx.insert('monedas', {
        'codigo': c,
        'nombre': n,
        'simbolo': s,
        'predeterminada': predeterminada ? 1 : 0,
        'uid': await _uidLibre(tx, 'monedas', uidMaestro('moneda', c)),
        'origen': origen,
      });
    });
  }

  @override
  Future<void> editarMoneda(int id, String codigo, String nombre, String simbolo, {bool predeterminada = false}) async {
    final c = codigo.trim().toUpperCase(), n = nombre.trim(), s = simbolo.trim();
    await _validarMoneda(c, n, s, salvoId: id);
    await db.transaction((tx) async {
      if (predeterminada) await tx.update('monedas', {'predeterminada': 0});
      await tx.update('monedas', {'codigo': c, 'nombre': n, 'simbolo': s, if (predeterminada) 'predeterminada': 1},
          where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> marcarPredeterminada(int id) => db.transaction((tx) async {
        await tx.update('monedas', {'predeterminada': 0});
        await tx.update('monedas', {'predeterminada': 1}, where: 'id = ?', whereArgs: [id]);
      });

  @override
  Future<void> eliminarMoneda(int id) async {
    final f = await db.query('monedas', where: 'id = ?', whereArgs: [id]);
    if (f.isEmpty) return;
    if (f.first['predeterminada'] == 1) {
      throw const ErrorZer('Es la moneda predeterminada. Marcá otra como predeterminada antes de eliminarla.');
    }
    final usadas = _entero(
            await db.rawQuery('SELECT COUNT(*) FROM compras WHERE moneda_id = ?', [id])) ??
        0;
    if (usadas > 0) throw ErrorZer('No se puede eliminar: hay $usadas compra(s) registradas en esta moneda.');
    await db.delete('monedas', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------- planes

  static const _sqlPlanes = '''
    SELECT pl.id, pl.nombre, pl.creado, pl.estado, pl.origen,
           (SELECT COUNT(*) FROM plan_items i WHERE i.plan_id = pl.id) AS items
    FROM planes pl''';

  @override
  Future<List<Plan>> planesActivos() async {
    final filas = await db.rawQuery("$_sqlPlanes WHERE pl.estado = 'activo' ORDER BY pl.creado DESC");
    return filas.map(Plan.desdeFila).toList();
  }

  @override
  Future<Plan?> plan(int id) async {
    final filas = await db.rawQuery('$_sqlPlanes WHERE pl.id = ?', [id]);
    return filas.isEmpty ? null : Plan.desdeFila(filas.first);
  }

  @override
  Future<int> crearPlan([String? nombre]) async {
    final n = (nombre ?? '').trim().isEmpty ? 'Plan del ${fecha(DateTime.now())}' : nombre!.trim();
    return db.insert('planes', {'nombre': n, 'creado': _ahora(), 'estado': 'activo', 'uid': nuevoUid(), 'origen': origen});
  }

  @override
  Future<void> renombrarPlan(int id, String nombre) async {
    final n = _limpio(nombre, 'del plan');
    await db.update('planes', {'nombre': n}, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> eliminarPlan(int id) async {
    final enUso = await db.query('compras',
        columns: ['id'], where: "plan_id = ? AND estado = 'abierta'", whereArgs: [id]);
    if (enUso.isNotEmpty) {
      throw const ErrorZer('Este plan se está usando en la compra abierta. Cerrala o cancelala primero.');
    }
    await db.delete('planes', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<Item>> itemsPlan(int planId) async {
    final filas = await db.rawQuery('''
      SELECT i.id, i.producto_id, p.nombre AS producto, t.nombre AS tipo, p.unidad,
             i.cantidad, i.tienda_id, ti.nombre AS tienda, i.descripcion, i.origen
      FROM plan_items i
      JOIN productos p ON p.id = i.producto_id
      JOIN tipos t ON t.id = p.tipo_id
      LEFT JOIN tiendas ti ON ti.id = i.tienda_id
      WHERE i.plan_id = ?''', [planId]);
    return filas.map(Item.desdeFila).toList()..sort(_ordenItems);
  }

  /// Agrega productos al plan (los que ya estaban se ignoran). Devuelve cuántos se agregaron.
  @override
  Future<int> agregarAPlan(int planId, Iterable<int> productoIds, {int? tiendaId}) async {
    return db.transaction((tx) async {
      final ya = (await tx.query('plan_items',
              columns: ['producto_id'], where: 'plan_id = ?', whereArgs: [planId]))
          .map((f) => f['producto_id'] as int)
          .toSet();
      var agregados = 0;
      for (final id in productoIds.toSet().difference(ya)) {
        await tx.insert('plan_items', {
          'plan_id': planId,
          'producto_id': id,
          'cantidad': 1,
          'tienda_id': tiendaId,
          'uid': nuevoUid(),
          'origen': origen,
        });
        await _sumarACompraAbierta(tx, planId, id);
        agregados++;
      }
      return agregados;
    });
  }

  /// Si el plan se está comprando (compra abierta), lo que se le agrega también entra en esa compra.
  static Future<void> _sumarACompraAbierta(DatabaseExecutor tx, int planId, int productoId) => tx.rawInsert('''
      INSERT INTO compra_items(compra_id, producto_id, cantidad, tienda_id, descripcion, comprado, planeado, uid, origen)
      SELECT c.id, i.producto_id, i.cantidad, i.tienda_id, i.descripcion, 0, 1, lower(hex(randomblob(16))), i.origen
      FROM plan_items i JOIN compras c ON c.plan_id = i.plan_id AND c.estado = 'abierta'
      WHERE i.plan_id = ? AND i.producto_id = ?
        AND NOT EXISTS (SELECT 1 FROM compra_items x WHERE x.compra_id = c.id AND x.producto_id = i.producto_id)''',
      [planId, productoId]);

  /// Un cambio en un renglón del plan se refleja en su compra abierta, si aún no se marcó como comprado.
  Future<void> _reflejarEnCompraAbierta(DatabaseExecutor tx, int itemId, String campo, Object? valor) =>
      tx.rawUpdate('''
      UPDATE compra_items SET $campo = ? WHERE comprado = 0 AND id IN (
        SELECT x.id FROM plan_items i
        JOIN compras c ON c.plan_id = i.plan_id AND c.estado = 'abierta'
        JOIN compra_items x ON x.compra_id = c.id AND x.producto_id = i.producto_id
        WHERE i.id = ?)''', [valor, itemId]);

  Future<void> _cambiarItemPlan(int itemId, String campo, Object? valor) => db.transaction((tx) async {
        await tx.update('plan_items', {campo: valor}, where: 'id = ?', whereArgs: [itemId]);
        await _reflejarEnCompraAbierta(tx, itemId, campo, valor);
      });

  @override
  Future<void> cambiarCantidadPlan(int itemId, double cantidad) async {
    if (cantidad <= 0) throw const ErrorZer('La cantidad debe ser mayor que cero.');
    await _cambiarItemPlan(itemId, 'cantidad', cantidad);
  }

  @override
  Future<void> cambiarDescripcionPlan(int itemId, String descripcion) =>
      _cambiarItemPlan(itemId, 'descripcion', descripcion.trim());

  @override
  Future<void> cambiarTiendaPlan(int itemId, int? tiendaId) => _cambiarItemPlan(itemId, 'tienda_id', tiendaId);

  @override
  Future<void> quitarDePlan(int itemId) => db.delete('plan_items', where: 'id = ?', whereArgs: [itemId]);

  // ---------------------------------------------------------------- compras

  static const _sqlCompras = '''
    SELECT c.id, c.numero, c.plan_id, pl.nombre AS plan_nombre, c.fecha, c.estado, c.cerrada, c.total, c.origen,
           c.archivada, c.moneda_id, m.simbolo AS moneda_simbolo, m.codigo AS moneda_codigo,
           (SELECT COUNT(*) FROM compra_items i WHERE i.compra_id = c.id) AS items,
           (SELECT COUNT(*) FROM compra_items i WHERE i.compra_id = c.id AND i.comprado = 1) AS comprados
    FROM compras c LEFT JOIN planes pl ON pl.id = c.plan_id
    LEFT JOIN monedas m ON m.id = c.moneda_id''';

  /// La compra en curso (solo puede haber una a la vez).
  @override
  Future<Compra?> compraAbierta() async {
    final filas = await db.rawQuery("$_sqlCompras WHERE c.estado = 'abierta' ORDER BY c.id LIMIT 1");
    return filas.isEmpty ? null : Compra.desdeFila(filas.first);
  }

  @override
  Future<Compra?> compra(int id) async {
    final filas = await db.rawQuery('$_sqlCompras WHERE c.id = ?', [id]);
    return filas.isEmpty ? null : Compra.desdeFila(filas.first);
  }

  @override
  Future<List<Compra>> comprasCerradas() async {
    final filas = await db.rawQuery("$_sqlCompras WHERE c.estado = 'cerrada' ORDER BY c.id DESC");
    return filas.map(Compra.desdeFila).toList();
  }

  /// Archiva (o desarchiva) una compra cerrada: el Historial la oculta (salvo «Ver archivadas»). No se borra nada.
  /// v1.29.0: se sincroniza; entre dos equipos gana el cambio más reciente (archivada_cambio).
  @override
  Future<void> archivarCompra(int compraId, bool archivada) async {
    final n = await db.update('compras', {'archivada': archivada ? 1 : 0, 'archivada_cambio': _ahoraUtc()},
        where: "id = ? AND estado = 'cerrada'", whereArgs: [compraId]);
    if (n == 0) throw const ErrorZer('Solo se pueden archivar compras cerradas.');
  }

  /// Empieza una compra con la fecha de hoy, copiando los productos del plan elegido (o vacía).
  @override
  Future<int> iniciarCompra({int? planId, DateTime? fechaCompra, int? monedaId}) async {
    if (await compraAbierta() != null) {
      throw const ErrorZer('Ya hay una compra abierta. Cerrala o cancelala antes de empezar otra.');
    }
    final moneda = monedaId ?? (await monedaPredeterminada())?.id;
    return db.transaction((tx) async {
      final numero = (_entero(await tx.rawQuery('SELECT COALESCE(MAX(numero), 0) FROM compras')) ?? 0) + 1;
      final id = await tx.insert('compras', {
        'numero': numero,
        'plan_id': planId,
        'moneda_id': moneda,
        'fecha': (fechaCompra ?? DateTime.now()).toIso8601String(),
        'estado': 'abierta',
        'total': 0,
        'uid': nuevoUid(),
        'origen': origen,
      });
      if (planId != null) {
        // Cada renglón conserva el equipo donde se planeó.
        await tx.rawInsert('''
          INSERT INTO compra_items(compra_id, producto_id, cantidad, tienda_id, descripcion, comprado, planeado,
                                   uid, origen)
          SELECT ?, producto_id, cantidad, tienda_id, descripcion, 0, 1, lower(hex(randomblob(16))), origen
          FROM plan_items WHERE plan_id = ?''', [id, planId]);
      }
      return id;
    });
  }

  @override
  Future<void> cambiarFechaCompra(int compraId, DateTime nueva) =>
      db.update('compras', {'fecha': nueva.toIso8601String()}, where: 'id = ?', whereArgs: [compraId]);

  @override
  Future<void> cambiarMonedaCompra(int compraId, int monedaId) =>
      db.update('compras', {'moneda_id': monedaId}, where: 'id = ?', whereArgs: [compraId]);

  /// Descarta la compra abierta (el plan queda como estaba).
  @override
  Future<void> cancelarCompra(int compraId) =>
      db.delete('compras', where: "id = ? AND estado = 'abierta'", whereArgs: [compraId]);

  @override
  Future<List<Item>> itemsCompra(int compraId) async {
    final filas = await db.rawQuery('''
      SELECT i.id, i.producto_id, p.nombre AS producto, t.nombre AS tipo, p.unidad,
             i.cantidad, i.tienda_id, ti.nombre AS tienda, i.precio, i.comprado, i.planeado,
             i.descripcion, i.origen
      FROM compra_items i
      JOIN productos p ON p.id = i.producto_id
      JOIN tipos t ON t.id = p.tipo_id
      LEFT JOIN tiendas ti ON ti.id = i.tienda_id
      WHERE i.compra_id = ?''', [compraId]);
    // Primero lo planeado; dentro de cada grupo, por tienda, tipo y producto.
    return filas.map(Item.desdeFila).toList()
      ..sort((a, b) {
        if (a.planeado != b.planeado) return a.planeado ? -1 : 1;
        final t = compararTexto(a.tienda ?? '~', b.tienda ?? '~');
        return t != 0 ? t : _ordenItems(a, b);
      });
  }

  /// Agrega productos no planeados a la compra. Devuelve cuántos se agregaron.
  @override
  Future<int> agregarACompra(int compraId, Iterable<int> productoIds) async {
    return db.transaction((tx) async {
      final ya = (await tx.query('compra_items',
              columns: ['producto_id'], where: 'compra_id = ?', whereArgs: [compraId]))
          .map((f) => f['producto_id'] as int)
          .toSet();
      var agregados = 0;
      for (final id in productoIds.toSet().difference(ya)) {
        await tx.insert('compra_items', {
          'compra_id': compraId,
          'producto_id': id,
          'cantidad': 1,
          'comprado': 0,
          'planeado': 0,
          'uid': nuevoUid(),
          'origen': origen,
        });
        agregados++;
      }
      return agregados;
    });
  }

  @override
  Future<void> marcarComprado(int itemId, bool comprado) => db.update(
      'compra_items', {'comprado': comprado ? 1 : 0}, where: 'id = ?', whereArgs: [itemId]);

  @override
  Future<void> cambiarPrecio(int itemId, double? precio) async {
    if (precio != null && precio < 0) throw const ErrorZer('El precio no puede ser negativo.');
    await db.update('compra_items', {'precio': precio}, where: 'id = ?', whereArgs: [itemId]);
  }

  @override
  Future<void> cambiarCantidadCompra(int itemId, double cantidad) async {
    if (cantidad <= 0) throw const ErrorZer('La cantidad debe ser mayor que cero.');
    await db.update('compra_items', {'cantidad': cantidad}, where: 'id = ?', whereArgs: [itemId]);
  }

  @override
  Future<void> cambiarTiendaCompra(int itemId, int? tiendaId) =>
      db.update('compra_items', {'tienda_id': tiendaId}, where: 'id = ?', whereArgs: [itemId]);

  @override
  Future<void> quitarDeCompra(int itemId) =>
      db.delete('compra_items', where: 'id = ?', whereArgs: [itemId]);

  /// Suma de los precios de los productos marcados como comprados.
  @override
  Future<double> totalMarcado(int compraId) async {
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(precio), 0) AS t FROM compra_items WHERE compra_id = ? AND comprado = 1',
        [compraId]);
    return (r.first['t'] as num).toDouble();
  }

  /// Cuántos productos de la compra no se marcaron como comprados.
  @override
  Future<int> pendientes(int compraId) async =>
      _entero(await db.rawQuery(
          'SELECT COUNT(*) FROM compra_items WHERE compra_id = ? AND comprado = 0', [compraId])) ??
      0;

  /// Cierra la compra: graba la fecha de cierre y el total gastado (suma de precios de lo comprado),
  /// da por ejecutado el plan de origen y, si se pide, pasa lo no comprado a un plan nuevo.
  @override
  Future<CierreCompra> cerrarCompra(int compraId, {bool pendientesAPlanNuevo = false}) async {
    return db.transaction((tx) async {
      final filas = await tx.query('compras', where: 'id = ?', whereArgs: [compraId]);
      if (filas.isEmpty) throw const ErrorZer('La compra no existe.');
      if (filas.first['estado'] != 'abierta') throw const ErrorZer('La compra ya estaba cerrada.');
      final planId = filas.first['plan_id'] as int?;
      final numero = (filas.first['numero'] as int?) ?? compraId;

      final r = await tx.rawQuery(
          'SELECT COALESCE(SUM(precio), 0) AS t FROM compra_items WHERE compra_id = ? AND comprado = 1',
          [compraId]);
      final total = (r.first['t'] as num).toDouble();

      await tx.update('compras', {'estado': 'cerrada', 'cerrada': _ahora(), 'total': total},
          where: 'id = ?', whereArgs: [compraId]);
      if (planId != null) {
        await tx.update('planes', {'estado': 'ejecutado'}, where: 'id = ?', whereArgs: [planId]);
      }

      int? planNuevoId;
      if (pendientesAPlanNuevo) {
        final faltan = _entero(await tx.rawQuery(
                'SELECT COUNT(*) FROM compra_items WHERE compra_id = ? AND comprado = 0', [compraId])) ??
            0;
        if (faltan > 0) {
          planNuevoId = await tx.insert('planes', {
            'nombre': 'Pendientes de ${numeroCompra(numero)}',
            'creado': _ahora(),
            'estado': 'activo',
            'uid': nuevoUid(),
            'origen': origen,
          });
          await tx.rawInsert('''
            INSERT INTO plan_items(plan_id, producto_id, cantidad, tienda_id, descripcion, uid, origen)
            SELECT ?, i.producto_id, i.cantidad, i.tienda_id, i.descripcion, lower(hex(randomblob(16))), ?
            FROM compra_items i JOIN productos p ON p.id = i.producto_id
            WHERE i.compra_id = ? AND i.comprado = 0 AND p.activo = 1''', [planNuevoId, origen, compraId]);
        }
      }
      return CierreCompra(compraId: compraId, total: total, planNuevoId: planNuevoId);
    });
  }

  // ---------------------------------------------------------------- sincronización

  /// Todos los datos de este equipo para mandar a otro (ver contrato/LEEME.md, «Sincronizar»).
  /// Las compras van solo cerradas (la abierta se sincroniza cuando se cierra).
  @override
  Future<Map<String, dynamic>> exportar() async {
    Future<List<Map<String, Object?>>> consulta(String sql) async =>
        [for (final f in await db.rawQuery(sql)) Map<String, Object?>.from(f)];
    return {
      'version': 1,
      'tipos': await consulta('SELECT uid, nombre, origen FROM tipos ORDER BY id'),
      'tiendas': await consulta('SELECT uid, nombre, origen FROM tiendas ORDER BY id'),
      'monedas': await consulta(
          'SELECT uid, codigo, nombre, simbolo, predeterminada, origen FROM monedas ORDER BY id'),
      'unidades': await consulta('SELECT uid, nombre, abreviatura, origen FROM unidades ORDER BY id'),
      'productos': await consulta('''
          SELECT p.uid, p.nombre, t.uid AS tipo_uid, p.unidad, p.activo, p.origen
          FROM productos p JOIN tipos t ON t.id = p.tipo_id ORDER BY p.id'''),
      'planes': await consulta('SELECT uid, nombre, creado, estado, origen FROM planes ORDER BY id'),
      'plan_items': await consulta('''
          SELECT i.uid, pl.uid AS plan_uid, p.uid AS producto_uid, i.cantidad, ti.uid AS tienda_uid, i.descripcion,
                 i.origen
          FROM plan_items i JOIN planes pl ON pl.id = i.plan_id JOIN productos p ON p.id = i.producto_id
          LEFT JOIN tiendas ti ON ti.id = i.tienda_id ORDER BY i.id'''),
      'compras': await consulta('''
          SELECT c.uid, c.numero, pl.uid AS plan_uid, c.fecha, c.estado, c.cerrada, c.total, m.uid AS moneda_uid,
                 c.origen, c.archivada, c.archivada_cambio
          FROM compras c LEFT JOIN planes pl ON pl.id = c.plan_id LEFT JOIN monedas m ON m.id = c.moneda_id
          WHERE c.estado = 'cerrada' ORDER BY c.id'''),
      'compra_items': await consulta('''
          SELECT i.uid, c.uid AS compra_uid, p.uid AS producto_uid, i.cantidad, ti.uid AS tienda_uid, i.precio,
                 i.comprado, i.planeado, i.descripcion, i.origen
          FROM compra_items i JOIN compras c ON c.id = i.compra_id JOIN productos p ON p.id = i.producto_id
          LEFT JOIN tiendas ti ON ti.id = i.tienda_id
          WHERE c.estado = 'cerrada' ORDER BY i.id'''),
    };
  }

  /// Suma a esta base lo que traiga [paquete] y no esté acá. No cambia ni borra nada de lo que ya hay:
  /// los maestros se reconocen por su uid o por su nombre (código en monedas), lo demás por su uid.
  /// Única excepción: un plan que en el otro equipo ya se compró (ejecutado) queda ejecutado también acá.
  /// Devuelve cuántas filas se agregaron de cada tabla y el total.
  @override
  Future<Map<String, int>> importar(Map<String, dynamic> paquete) async {
    List<Map<String, dynamic>> filas(String t) =>
        [for (final f in (paquete[t] as List?) ?? const []) (f as Map).cast<String, dynamic>()];
    final agregados = {for (final t in tablasSincronizadas) t: 0};

    // uid del otro equipo → id de esta base (los maestros pueden coincidir por nombre con otro uid).
    final mapa = {for (final t in tablasSincronizadas) t: <Object, int>{}};
    var completados = 0;
    var archivados = 0; // v1.29.0: compras que cambiaron de archivada/desarchivada por un cambio más reciente

    await db.transaction((tx) async {
      Future<int?> idPorUid(String tabla, Object? uid) async {
        if (uid == null) return null;
        final ya = mapa[tabla]![uid];
        if (ya != null) return ya;
        final id = _entero(await tx.rawQuery('SELECT id FROM $tabla WHERE uid = ?', [uid]));
        if (id != null) mapa[tabla]![uid] = id;
        return id;
      }

      Future<int?> idPor(String tabla, String campo, Object? valor) async {
        if (valor == null) return null;
        return _entero(await tx.rawQuery('SELECT id FROM $tabla WHERE $campo = ?', [valor]));
      }

      String texto(Map<String, dynamic> f, String k) => (f[k] as String?) ?? '';
      num? numero(Map<String, dynamic> f, String k) => f[k] as num?;

      // Maestros con nombre: categorías y tiendas
      /// Maestro ya existente (por uid o por [campo]): lo anota en el mapa y devuelve true.
      Future<bool> yaEsta(String t, Map<String, dynamic> f, String campo) async {
        if (await idPorUid(t, f['uid']) != null) return true;
        final id = await idPor(t, campo, f[campo]);
        if (id == null) return false;
        if (f['uid'] != null) mapa[t]![f['uid'] as Object] = id;
        return true;
      }

      for (final t in ['tipos', 'tiendas']) {
        for (final f in filas(t)) {
          if (await yaEsta(t, f, 'nombre')) continue;
          await tx.insert(t, {'nombre': texto(f, 'nombre'), 'uid': f['uid'], 'origen': texto(f, 'origen')});
          agregados[t] = agregados[t]! + 1;
        }
      }
      for (final f in filas('monedas')) {
        if (await yaEsta('monedas', f, 'codigo')) continue;
        // La moneda predeterminada de cada equipo no cambia al sincronizar.
        await tx.insert('monedas', {
          'codigo': texto(f, 'codigo'),
          'nombre': texto(f, 'nombre'),
          'simbolo': texto(f, 'simbolo'),
          'predeterminada': 0,
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['monedas'] = agregados['monedas']! + 1;
      }
      for (final f in filas('unidades')) {
        if (await yaEsta('unidades', f, 'abreviatura') || await yaEsta('unidades', f, 'nombre')) continue;
        await tx.insert('unidades', {
          'nombre': texto(f, 'nombre'),
          'abreviatura': texto(f, 'abreviatura'),
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['unidades'] = agregados['unidades']! + 1;
      }
      for (final f in filas('productos')) {
        if (await yaEsta('productos', f, 'nombre')) continue;
        final tipo = await idPorUid('tipos', f['tipo_uid']);
        if (tipo == null) continue;
        await tx.insert('productos', {
          'nombre': texto(f, 'nombre'),
          'tipo_id': tipo,
          'unidad': await _unidadDelMaestro(tx, texto(f, 'unidad'), texto(f, 'origen')),
          'activo': numero(f, 'activo') ?? 1,
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['productos'] = agregados['productos']! + 1;
      }
      for (final f in filas('planes')) {
        final ya = await idPorUid('planes', f['uid']);
        if (ya != null) {
          if (f['estado'] == 'ejecutado') {
            await tx.update('planes', {'estado': 'ejecutado'}, where: 'id = ?', whereArgs: [ya]);
          }
          continue;
        }
        await tx.insert('planes', {
          'nombre': texto(f, 'nombre'),
          'creado': texto(f, 'creado'),
          'estado': texto(f, 'estado'),
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['planes'] = agregados['planes']! + 1;
      }
      for (final f in filas('plan_items')) {
        final planId = await idPorUid('planes', f['plan_uid']);
        final prodId = await idPorUid('productos', f['producto_uid']);
        // El mismo renglón (por uid, o el mismo producto en el mismo plan): solo se completan los datos que
        // acá están vacíos (tienda y descripción); nunca se pisa lo que ya hay.
        final ya = await idPorUid('plan_items', f['uid']) ??
            (planId == null || prodId == null
                ? null
                : _entero(await tx.rawQuery(
                    'SELECT id FROM plan_items WHERE plan_id = ? AND producto_id = ?', [planId, prodId])));
        if (ya != null) {
          final tienda = await idPorUid('tiendas', f['tienda_uid']);
          final descripcion = texto(f, 'descripcion').trim();
          if (tienda != null) {
            final n = await tx.rawUpdate(
                'UPDATE plan_items SET tienda_id = ? WHERE id = ? AND tienda_id IS NULL', [tienda, ya]);
            if (n > 0) {
              completados++;
              await _reflejarEnCompraAbierta(tx, ya, 'tienda_id', tienda);
            }
          }
          if (descripcion.isNotEmpty) {
            final n = await tx.rawUpdate(
                "UPDATE plan_items SET descripcion = ? WHERE id = ? AND descripcion = ''", [descripcion, ya]);
            if (n > 0) {
              completados++;
              await _reflejarEnCompraAbierta(tx, ya, 'descripcion', descripcion);
            }
          }
          continue;
        }
        if (planId == null || prodId == null) continue;
        await tx.insert('plan_items', {
          'plan_id': planId,
          'producto_id': prodId,
          'cantidad': numero(f, 'cantidad') ?? 1,
          'tienda_id': await idPorUid('tiendas', f['tienda_uid']),
          'descripcion': texto(f, 'descripcion'),
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        await _sumarACompraAbierta(tx, planId, prodId);
        agregados['plan_items'] = agregados['plan_items']! + 1;
      }
      final monedaPred = (await monedaPredeterminadaEn(tx))?.id;
      for (final f in filas('compras')) {
        if (f['estado'] != 'cerrada') continue;
        final archivada = f['archivada'] == true || f['archivada'] == 1 ? 1 : 0;
        final cambio = f['archivada_cambio'] is String && (f['archivada_cambio'] as String).isNotEmpty
            ? f['archivada_cambio'] as String
            : null;
        final ya = await idPorUid('compras', f['uid']);
        if (ya != null) {
          // v1.29.0: la compra ya está; solo se trae su archivada/desarchivada si ese cambio es más reciente.
          if (cambio == null) continue;
          final local = (await tx.rawQuery('SELECT archivada, archivada_cambio FROM compras WHERE id = ?', [ya])).first;
          final cambioLocal = local['archivada_cambio'] as String?;
          if (cambioLocal != null && cambio.compareTo(cambioLocal) <= 0) continue;
          await tx.update('compras', {'archivada': archivada, 'archivada_cambio': cambio},
              where: 'id = ?', whereArgs: [ya]);
          if (((local['archivada'] as num?) ?? 0).toInt() != archivada) archivados++;
          continue;
        }
        await tx.insert('compras', {
          'archivada': archivada,
          'archivada_cambio': cambio,
          'numero': numero(f, 'numero'),
          'plan_id': await idPorUid('planes', f['plan_uid']),
          'fecha': texto(f, 'fecha'),
          'estado': 'cerrada',
          'cerrada': f['cerrada'],
          'total': numero(f, 'total') ?? 0,
          'moneda_id': await idPorUid('monedas', f['moneda_uid']) ?? monedaPred,
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['compras'] = agregados['compras']! + 1;
      }
      for (final f in filas('compra_items')) {
        if (await idPorUid('compra_items', f['uid']) != null) continue;
        final compraId = await idPorUid('compras', f['compra_uid']);
        final prodId = await idPorUid('productos', f['producto_uid']);
        if (compraId == null || prodId == null) continue;
        final repetido = await tx.rawQuery(
            'SELECT 1 FROM compra_items WHERE compra_id = ? AND producto_id = ?', [compraId, prodId]);
        if (repetido.isNotEmpty) continue;
        await tx.insert('compra_items', {
          'compra_id': compraId,
          'producto_id': prodId,
          'cantidad': numero(f, 'cantidad') ?? 1,
          'tienda_id': await idPorUid('tiendas', f['tienda_uid']),
          'precio': numero(f, 'precio'),
          'comprado': numero(f, 'comprado') ?? 0,
          'planeado': numero(f, 'planeado') ?? 1,
          'descripcion': texto(f, 'descripcion'),
          'uid': f['uid'],
          'origen': texto(f, 'origen'),
        });
        agregados['compra_items'] = agregados['compra_items']! + 1;
      }
    });
    return {
      ...agregados,
      'completados': completados,
      'archivados': archivados,
      'total': agregados.values.fold(0, (a, b) => a + b) + completados + archivados,
    };
  }

  static Future<Moneda?> monedaPredeterminadaEn(DatabaseExecutor db) async {
    final f = await db.query('monedas', orderBy: 'predeterminada DESC, id', limit: 1);
    return f.isEmpty ? null : Moneda.desdeFila(f.first);
  }

  /// Lo que hace el equipo que recibe una sincronización (la Mac): suma lo que le mandan y devuelve todo lo
  /// suyo, para que el otro equipo sume lo que le falta. {"agregados": {...}, "paquete": {...}}
  @override
  Future<Map<String, dynamic>> sincronizar(Map<String, dynamic> paquete) async {
    final agregados = await importar(paquete);
    return {'agregados': agregados, 'paquete': await exportar()};
  }
}
