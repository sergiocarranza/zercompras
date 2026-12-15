// Base SQLite de este iPhone/iPad: esquema, datos iniciales, migraciones y consultas.
// Gemelo de zercompras/nucleo/lib/repositorio_sqlite.dart: mismas tablas (versión de esquema 2),
// mismas reglas y mismos mensajes. Se comprueba con zercompras/contrato/casos.json.
import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Envoltorio mínimo de SQLite3.
final class SQLite {
    private var db: OpaquePointer?

    init(ruta: String) throws {
        if sqlite3_open_v2(ruta, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK {
            let m = db.map { String(cString: sqlite3_errmsg($0)) } ?? "?"
            throw ErrorZer("No se pudo abrir la base (\(m)).")
        }
    }

    func cerrar() {
        if db != nil { sqlite3_close(db); db = nil }
    }

    deinit { cerrar() }

    private var ultimoError: String { db.map { String(cString: sqlite3_errmsg($0)) } ?? "base cerrada" }

    func ejecutar(_ sql: String) throws {
        var err: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
            let m = err.map { String(cString: $0) } ?? ultimoError
            sqlite3_free(err)
            throw ErrorZer("Error de la base: \(m)")
        }
    }

    private func preparar(_ sql: String, _ args: [Any?]) throws -> OpaquePointer {
        var st: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK, let st else {
            throw ErrorZer("Error de la base: \(ultimoError)")
        }
        for (i, a) in args.enumerated() {
            let n = Int32(i + 1)
            switch a {
            case nil, is NSNull: sqlite3_bind_null(st, n)
            case let v as Bool: sqlite3_bind_int64(st, n, v ? 1 : 0)
            case let v as Int: sqlite3_bind_int64(st, n, Int64(v))
            case let v as Int64: sqlite3_bind_int64(st, n, v)
            case let v as Double: sqlite3_bind_double(st, n, v)
            case let v as String: sqlite3_bind_text(st, n, v, -1, SQLITE_TRANSIENT)
            default: sqlite3_bind_text(st, n, "\(a!)", -1, SQLITE_TRANSIENT)
            }
        }
        return st
    }

    /// Filas como diccionarios (INTEGER → Int, REAL → Double, TEXT → String, NULL → NSNull).
    func consultar(_ sql: String, _ args: [Any?] = []) throws -> [Fila] {
        let st = try preparar(sql, args)
        defer { sqlite3_finalize(st) }
        var filas: [Fila] = []
        while true {
            let r = sqlite3_step(st)
            if r == SQLITE_DONE { break }
            guard r == SQLITE_ROW else { throw ErrorZer("Error de la base: \(ultimoError)") }
            var f: Fila = [:]
            for c in 0..<sqlite3_column_count(st) {
                let nombre = String(cString: sqlite3_column_name(st, c))
                switch sqlite3_column_type(st, c) {
                case SQLITE_INTEGER: f[nombre] = Int(sqlite3_column_int64(st, c))
                case SQLITE_FLOAT: f[nombre] = sqlite3_column_double(st, c)
                case SQLITE_TEXT: f[nombre] = String(cString: sqlite3_column_text(st, c))
                default: f[nombre] = NSNull()
                }
            }
            filas.append(f)
        }
        return filas
    }

    /// Ejecuta un INSERT/UPDATE/DELETE. Devuelve el id insertado.
    @discardableResult
    func correr(_ sql: String, _ args: [Any?] = []) throws -> Int {
        let st = try preparar(sql, args)
        defer { sqlite3_finalize(st) }
        let r = sqlite3_step(st)
        guard r == SQLITE_DONE || r == SQLITE_ROW else { throw ErrorZer("Error de la base: \(ultimoError)") }
        return Int(sqlite3_last_insert_rowid(db))
    }

    /// Ejecuta un UPDATE/DELETE. Devuelve cuántas filas cambió.
    @discardableResult
    func cambiar(_ sql: String, _ args: [Any?] = []) throws -> Int {
        try correr(sql, args)
        return Int(sqlite3_changes(db))
    }

    /// Primer valor de la primera fila, como entero.
    func entero(_ sql: String, _ args: [Any?] = []) throws -> Int? {
        try consultar(sql, args).first.flatMap { f in f.values.first.flatMap(valorInt) }
    }
}

/// Identificador global de una fila (para sincronizar entre equipos): 32 letras hexadecimales.
func nuevoUid() -> String { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }

/// Identificador global de un maestro: sale del nombre (o código), así «Papas» es la misma fila en todos los
/// equipos aunque se haya creado por separado. Por ejemplo «producto:papel higienico», «moneda:pen».
func uidMaestro(_ clase: String, _ clave: String) -> String { "\(clase):\(sinAcentos(clave))" }

/// Tablas que se sincronizan, en el orden en que se importan.
let tablasSincronizadas = ["tipos", "tiendas", "monedas", "unidades", "productos", "planes", "plan_items", "compras",
                           "compra_items"]

/// Las tablas que existían en la versión 3 del esquema (cuando se agregaron uid y origen).
private let tablasVersion3 = ["tipos", "tiendas", "monedas", "productos", "planes", "plan_items", "compras", "compra_items"]

/// Unidades iniciales: nombre y abreviatura.
let unidadesIniciales: [(String, String)] = [("Kilo", "Kg"), ("Gramos", "g"), ("Unidad", "und"), ("Paquete", "Paq"),
                                             ("Bolsa", "Bag")]

final class BaseLocal: Almacen, @unchecked Sendable {
    static let versionEsquema = 7

    /// Equipo donde se ingresan los datos nuevos: «mac», «iphone», «ipad»… («» = sin dato).
    var origen = ""
    private let db: SQLite
    private let cerrojo = NSRecursiveLock()

    /// Abre (o crea) la base en [ruta]. ":memory:" sirve para pruebas.
    init(ruta: String) throws {
        db = try SQLite(ruta: ruta)
        try db.ejecutar("PRAGMA foreign_keys = ON")
        try migrar()
    }

    private static var deLaAppAbierta: BaseLocal?

    /// La base de la app, en Application Support/zercompras.db (una sola conexión para toda la app).
    static func deLaApp() throws -> BaseLocal {
        if let b = deLaAppAbierta { return b }
        let carpeta = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let b = try BaseLocal(ruta: carpeta.appendingPathComponent("zercompras.db").path)
        deLaAppAbierta = b
        return b
    }

    var descripcion: String { "Datos de este equipo" }

    func cerrar() async { db.cerrar() }

    // ------------------------------------------------------------------ utilidades

    private func con<T>(_ f: () throws -> T) throws -> T {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return try f()
    }

    private func transaccion<T>(_ f: () throws -> T) throws -> T {
        try con {
            try db.ejecutar("BEGIN IMMEDIATE")
            do {
                let r = try f()
                try db.ejecutar("COMMIT")
                return r
            } catch {
                try? db.ejecutar("ROLLBACK")
                throw error
            }
        }
    }

    private static func ahora() -> String { isoLocal(Date()) }

    private func limpio(_ s: String, _ que: String) throws -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { throw ErrorZer("Escribí el nombre \(que).") }
        return t
    }

    private func existe(_ tabla: String, _ nombre: String, salvoId: Int? = nil) throws -> Bool {
        let filas = try salvoId == nil
            ? db.consultar("SELECT id FROM \(tabla) WHERE nombre = ?", [nombre])
            : db.consultar("SELECT id FROM \(tabla) WHERE nombre = ? AND id <> ?", [nombre, salvoId])
        return !filas.isEmpty
    }

    // ------------------------------------------------------------------ esquema

    private func migrar() throws {
        let version = try db.entero("PRAGMA user_version") ?? 0
        if version >= BaseLocal.versionEsquema { return }
        try transaccion {
            if version < 1 {
                try crearEsquema()
                try cargarDatosIniciales()
            }
            if version < 2 { try migrarA2() }
            if version < 3 { try migrarA3() }
            if version < 4 { try migrarA4() }
            if version < 5 { try migrarA5() }
            if version < 6 { try migrarA6() }
            if version < 7 { try migrarA7() }
            try db.ejecutar("PRAGMA user_version = \(BaseLocal.versionEsquema)")
        }
    }

    private func crearEsquema() throws {
        try db.ejecutar("""
            CREATE TABLE tipos(
              id     INTEGER PRIMARY KEY AUTOINCREMENT,
              nombre TEXT NOT NULL UNIQUE COLLATE NOCASE
            );
            CREATE TABLE tiendas(
              id     INTEGER PRIMARY KEY AUTOINCREMENT,
              nombre TEXT NOT NULL UNIQUE COLLATE NOCASE
            );
            CREATE TABLE productos(
              id      INTEGER PRIMARY KEY AUTOINCREMENT,
              nombre  TEXT NOT NULL UNIQUE COLLATE NOCASE,
              tipo_id INTEGER NOT NULL REFERENCES tipos(id),
              unidad  TEXT NOT NULL DEFAULT '',
              activo  INTEGER NOT NULL DEFAULT 1
            );
            CREATE TABLE planes(
              id     INTEGER PRIMARY KEY AUTOINCREMENT,
              nombre TEXT NOT NULL,
              creado TEXT NOT NULL,
              estado TEXT NOT NULL DEFAULT 'activo'
            );
            CREATE TABLE plan_items(
              id          INTEGER PRIMARY KEY AUTOINCREMENT,
              plan_id     INTEGER NOT NULL REFERENCES planes(id) ON DELETE CASCADE,
              producto_id INTEGER NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
              cantidad    REAL NOT NULL DEFAULT 1,
              tienda_id   INTEGER REFERENCES tiendas(id) ON DELETE SET NULL,
              UNIQUE(plan_id, producto_id)
            );
            CREATE TABLE compras(
              id      INTEGER PRIMARY KEY AUTOINCREMENT,
              plan_id INTEGER REFERENCES planes(id) ON DELETE SET NULL,
              fecha   TEXT NOT NULL,
              estado  TEXT NOT NULL DEFAULT 'abierta',
              cerrada TEXT,
              total   REAL NOT NULL DEFAULT 0
            );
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
            );
            CREATE INDEX ix_plan_items_plan ON plan_items(plan_id);
            CREATE INDEX ix_compra_items_compra ON compra_items(compra_id);
            """)
    }

    private func cargarDatosIniciales() throws {
        let datos: [(String, [(String, String)])] = [
            ("Vegetales", [("Papas", "kg"), ("Cebolla", "kg"), ("Calabaza", "kg"), ("Tomate", "kg"),
                           ("Zanahoria", "kg"), ("Lechuga", "und"), ("Ajo", "und")]),
            ("Frutas", [("Plátano", "kg"), ("Manzana", "kg"), ("Naranja", "kg"), ("Limón", "kg"), ("Palta", "kg")]),
            ("Carnes", [("Pollo", "kg"), ("Carne molida", "kg"), ("Bistec", "kg"), ("Pescado", "kg")]),
            ("Limpieza", [("Detergente", "und"), ("Lejía", "und"), ("Lavavajillas", "und"), ("Esponjas", "und"),
                          ("Bolsas de basura", "und")]),
            ("Tocador", [("Papel higiénico", "paq"), ("Jabón", "und"), ("Pasta dental", "und"), ("Champú", "und"),
                         ("Desodorante", "und")]),
        ]
        for (tipo, productos) in datos {
            let tipoId = try db.correr("INSERT INTO tipos(nombre) VALUES (?)", [tipo])
            for (nombre, unidad) in productos {
                try db.correr("INSERT INTO productos(nombre, tipo_id, unidad) VALUES (?, ?, ?)", [nombre, tipoId, unidad])
            }
        }
        for t in ["Supermercado", "Mercado"] { try db.correr("INSERT INTO tiendas(nombre) VALUES (?)", [t]) }
    }

    /// Versión 2: maestro de monedas y moneda de cada compra.
    // Las migraciones se pueden repetir sin error: antes de agregar una tabla, columna o índice se fijan si ya está
    // (por si una actualización anterior quedó a medias).

    private func tieneColumna(_ tabla: String, _ columna: String) throws -> Bool {
        try db.consultar("PRAGMA table_info(\(tabla))").contains { valorTexto($0["name"]) == columna }
    }

    private func agregarColumna(_ tabla: String, _ columna: String, _ definicion: String) throws {
        if try !tieneColumna(tabla, columna) {
            try db.ejecutar("ALTER TABLE \(tabla) ADD COLUMN \(columna) \(definicion)")
        }
    }

    private func migrarA2() throws {
        try db.ejecutar("""
            CREATE TABLE IF NOT EXISTS monedas(
              id             INTEGER PRIMARY KEY AUTOINCREMENT,
              codigo         TEXT NOT NULL UNIQUE COLLATE NOCASE,
              nombre         TEXT NOT NULL,
              simbolo        TEXT NOT NULL,
              predeterminada INTEGER NOT NULL DEFAULT 0
            )
            """)
        if (try db.entero("SELECT COUNT(*) FROM monedas") ?? 0) == 0 {
            try db.correr("INSERT INTO monedas(codigo, nombre, simbolo, predeterminada) VALUES ('PEN', 'Sol', 'S/', 1)")
            try db.correr("INSERT INTO monedas(codigo, nombre, simbolo) VALUES ('USD', 'Dólar estadounidense', 'US$')")
            try db.correr("INSERT INTO monedas(codigo, nombre, simbolo) VALUES ('ARS', 'Peso argentino', '$')")
        }
        let sol = try db.entero("SELECT id FROM monedas ORDER BY predeterminada DESC, id LIMIT 1")
        try agregarColumna("compras", "moneda_id", "INTEGER REFERENCES monedas(id)")
        try db.correr("UPDATE compras SET moneda_id = ? WHERE moneda_id IS NULL", [sol])
    }

    /// Versión 4: descripción de cada producto del plan (marca, tamaño, «el de oferta»…). Pasa a la compra.
    private func migrarA4() throws {
        for t in ["plan_items", "compra_items"] {
            try agregarColumna(t, "descripcion", "TEXT NOT NULL DEFAULT ''")
        }
    }

    /// Versión 5: maestro de unidades. La unidad de cada producto se guarda como su abreviatura; las que ya
    /// estaban en uso y no son de las iniciales se agregan al maestro.
    /// Versión 7 (v1.29.0): cuándo se archivó o desarchivó cada compra (UTC, con milisegundos), para sincronizarlo:
    /// entre dos equipos gana el cambio más reciente.
    private func migrarA7() throws {
        try agregarColumna("compras", "archivada_cambio", "TEXT")
    }

    /// Momento en UTC con milisegundos («2026-12-15T02:40:00.123Z»), igual que en Dart: se compara como texto.
    static func ahoraUtc() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: Date())
    }

    /// Versión 6: compras archivadas (v1.24.0). Archivar solo las oculta del Historial; no se borra nada.
    private func migrarA6() throws {
        try agregarColumna("compras", "archivada", "INTEGER NOT NULL DEFAULT 0")
    }

    private func migrarA5() throws {
        try db.ejecutar("""
            CREATE TABLE IF NOT EXISTS unidades(
              id          INTEGER PRIMARY KEY AUTOINCREMENT,
              nombre      TEXT NOT NULL UNIQUE COLLATE NOCASE,
              abreviatura TEXT NOT NULL UNIQUE COLLATE NOCASE,
              uid         TEXT,
              origen      TEXT NOT NULL DEFAULT ''
            );
            CREATE UNIQUE INDEX IF NOT EXISTS ux_unidades_uid ON unidades(uid);
            """)
        for (nombre, abreviatura) in unidadesIniciales {
            try db.correr("INSERT OR IGNORE INTO unidades(nombre, abreviatura, uid) VALUES (?, ?, ?)",
                          [nombre, abreviatura, uidMaestro("unidad", abreviatura)])
        }
        for f in try db.consultar("SELECT DISTINCT unidad FROM productos WHERE trim(unidad) <> ''") {
            let antes = valorTexto(f["unidad"]) ?? ""
            let ahora = try unidadDelMaestro(antes, origen: "")
            if ahora != antes { try db.correr("UPDATE productos SET unidad = ? WHERE unidad = ?", [ahora, antes]) }
        }
    }

    /// La abreviatura del maestro que corresponde a [unidad] (por abreviatura o por nombre, sin distinguir
    /// mayúsculas). Si no está, se agrega al maestro con ese texto como nombre y abreviatura. «» queda «».
    private func unidadDelMaestro(_ unidad: String, origen: String) throws -> String {
        let u = unidad.trimmingCharacters(in: .whitespacesAndNewlines)
        if u.isEmpty { return "" }
        if let a = try db.consultar(
            "SELECT abreviatura FROM unidades WHERE abreviatura = ? OR nombre = ? ORDER BY abreviatura = ? DESC LIMIT 1",
            [u, u, u]).first.flatMap({ valorTexto($0["abreviatura"]) }) {
            return a
        }
        try db.correr("INSERT INTO unidades(nombre, abreviatura, uid, origen) VALUES (?, ?, ?, ?)",
                      [u, u, uidLibre("unidades", uidMaestro("unidad", u)), origen])
        return u
    }

    /// Versión 3: sincronización entre equipos. Cada fila tiene un identificador global (uid) y el equipo donde
    /// se ingresó (origen); cada compra, su número (que viaja con ella a los otros equipos).
    private func migrarA3() throws {
        for t in tablasVersion3 {
            try agregarColumna(t, "uid", "TEXT")
            try agregarColumna(t, "origen", "TEXT NOT NULL DEFAULT ''")
        }
        try agregarColumna("compras", "numero", "INTEGER")
        try db.ejecutar("UPDATE compras SET numero = id WHERE numero IS NULL")
        let maestros: [(String, String, String)] = [("tipos", "tipo", "nombre"), ("tiendas", "tienda", "nombre"),
                                                    ("productos", "producto", "nombre"), ("monedas", "moneda", "codigo")]
        for (tabla, clase, campo) in maestros {
            for f in try db.consultar("SELECT id, \(campo) AS clave FROM \(tabla) WHERE uid IS NULL ORDER BY id") {
                let uid = try uidLibre(tabla, uidMaestro(clase, valorTexto(f["clave"]) ?? ""))
                try db.correr("UPDATE \(tabla) SET uid = ? WHERE id = ?", [uid, valorInt(f["id"])])
            }
        }
        for t in tablasVersion3 {
            try db.ejecutar("UPDATE \(t) SET uid = lower(hex(randomblob(16))) WHERE uid IS NULL")
            try db.ejecutar("CREATE UNIQUE INDEX IF NOT EXISTS ux_\(t)_uid ON \(t)(uid)")
        }
    }

    /// [base] si nadie lo usa en [tabla]; si no, [base] con un agregado al azar.
    private func uidLibre(_ tabla: String, _ base: String) throws -> String {
        try db.consultar("SELECT 1 FROM \(tabla) WHERE uid = ?", [base]).isEmpty ? base : "\(base):\(nuevoUid().prefix(6))"
    }

    // ------------------------------------------------------------------ tipos

    func tipos() async throws -> [Tipo] {
        try con { try db.consultar("SELECT id, nombre, origen FROM tipos").map(Tipo.init(fila:)) }
            .sorted { compararTexto($0.nombre, $1.nombre) < 0 }
    }

    func crearTipo(nombre: String) async throws -> Int {
        try con {
            let n = try limpio(nombre, "de la categoría")
            if try existe("tipos", n) { throw ErrorZer("Ya existe la categoría «\(n)».") }
            return try db.correr("INSERT INTO tipos(nombre, uid, origen) VALUES (?, ?, ?)",
                                 [n, uidLibre("tipos", uidMaestro("tipo", n)), origen])
        }
    }

    func renombrarTipo(id: Int, nombre: String) async throws {
        try con {
            let n = try limpio(nombre, "de la categoría")
            if try existe("tipos", n, salvoId: id) { throw ErrorZer("Ya existe la categoría «\(n)».") }
            try db.correr("UPDATE tipos SET nombre = ? WHERE id = ?", [n, id])
        }
    }

    func eliminarTipo(id: Int) async throws {
        try con {
            let usados = try db.entero("SELECT COUNT(*) FROM productos WHERE tipo_id = ?", [id]) ?? 0
            if usados > 0 {
                throw ErrorZer("No se puede eliminar: hay \(usados) producto(s) de esta categoría. "
                    + "Cambiales la categoría o eliminalos primero.")
            }
            try db.correr("DELETE FROM tipos WHERE id = ?", [id])
        }
    }

    // ------------------------------------------------------------------ tiendas

    func tiendas() async throws -> [Tienda] {
        try con { try db.consultar("SELECT id, nombre, origen FROM tiendas").map(Tienda.init(fila:)) }
            .sorted { compararTexto($0.nombre, $1.nombre) < 0 }
    }

    func crearTienda(nombre: String) async throws -> Int {
        try con {
            let n = try limpio(nombre, "de la tienda")
            if try existe("tiendas", n) { throw ErrorZer("Ya existe la tienda «\(n)».") }
            return try db.correr("INSERT INTO tiendas(nombre, uid, origen) VALUES (?, ?, ?)",
                                 [n, uidLibre("tiendas", uidMaestro("tienda", n)), origen])
        }
    }

    func renombrarTienda(id: Int, nombre: String) async throws {
        try con {
            let n = try limpio(nombre, "de la tienda")
            if try existe("tiendas", n, salvoId: id) { throw ErrorZer("Ya existe la tienda «\(n)».") }
            try db.correr("UPDATE tiendas SET nombre = ? WHERE id = ?", [n, id])
        }
    }

    /// Los planes y compras que la usaban quedan sin tienda.
    func eliminarTienda(id: Int) async throws {
        try con { try db.correr("DELETE FROM tiendas WHERE id = ?", [id]) }
    }

    // ------------------------------------------------------------------ productos

    func productos() async throws -> [Producto] {
        try con {
            try db.consultar("""
                SELECT p.id, p.nombre, p.tipo_id, p.unidad, p.origen, t.nombre AS tipo_nombre
                FROM productos p JOIN tipos t ON t.id = p.tipo_id
                WHERE p.activo = 1
                """).map(Producto.init(fila:))
        }.sorted {
            let t = compararTexto($0.tipoNombre, $1.tipoNombre)
            return (t != 0 ? t : compararTexto($0.nombre, $1.nombre)) < 0
        }
    }

    func crearProducto(nombre: String, tipoId: Int, unidad: String) async throws -> Int {
        try con {
            let n = try limpio(nombre, "del producto")
            let u = try unidadDelMaestro(unidad, origen: origen)
            let previo = try db.consultar("SELECT id, activo FROM productos WHERE nombre = ?", [n])
            if let p = previo.first {
                if valorInt(p["activo"]) == 1 { throw ErrorZer("Ya existe el producto «\(n)».") }
                // Estaba oculto (se había eliminado pero tenía historial): se reactiva.
                let id = valorInt(p["id"])!
                try db.correr("UPDATE productos SET nombre = ?, tipo_id = ?, unidad = ?, activo = 1 WHERE id = ?",
                              [n, tipoId, u, id])
                return id
            }
            return try db.correr("INSERT INTO productos(nombre, tipo_id, unidad, uid, origen) VALUES (?, ?, ?, ?, ?)",
                                 [n, tipoId, u, uidLibre("productos", uidMaestro("producto", n)), origen])
        }
    }

    func editarProducto(id: Int, nombre: String, tipoId: Int, unidad: String) async throws {
        try con {
            let n = try limpio(nombre, "del producto")
            if try existe("productos", n, salvoId: id) { throw ErrorZer("Ya existe el producto «\(n)».") }
            try db.correr("UPDATE productos SET nombre = ?, tipo_id = ?, unidad = ? WHERE id = ?",
                          [n, tipoId, try unidadDelMaestro(unidad, origen: origen), id])
        }
    }

    /// Si el producto figura en compras ya registradas solo se oculta (para no perder el historial).
    func eliminarProducto(id: Int) async throws {
        try con {
            let enCompras = try db.entero("SELECT COUNT(*) FROM compra_items WHERE producto_id = ?", [id]) ?? 0
            if enCompras > 0 {
                try transaccion {
                    try db.correr("UPDATE productos SET activo = 0 WHERE id = ?", [id])
                    try db.correr("DELETE FROM plan_items WHERE producto_id = ?", [id])
                }
            } else {
                try db.correr("DELETE FROM productos WHERE id = ?", [id])
            }
        }
    }

    // ------------------------------------------------------------------ unidades

    func unidades() async throws -> [Unidad] {
        try con { try db.consultar("SELECT id, nombre, abreviatura, origen FROM unidades").map(Unidad.init(fila:)) }
            .sorted { compararTexto($0.nombre, $1.nombre) < 0 }
    }

    private func validarUnidad(_ nombre: String, _ abreviatura: String, salvoId: Int? = nil) throws {
        if nombre.isEmpty { throw ErrorZer("Escribí el nombre de la unidad.") }
        if abreviatura.isEmpty { throw ErrorZer("Escribí la abreviatura de la unidad (por ejemplo Kg).") }
        let otra = salvoId.map { " AND id <> \($0)" } ?? ""
        if try !db.consultar("SELECT 1 FROM unidades WHERE nombre = ?\(otra)", [nombre]).isEmpty {
            throw ErrorZer("Ya existe la unidad «\(nombre)».")
        }
        if try !db.consultar("SELECT 1 FROM unidades WHERE abreviatura = ?\(otra)", [abreviatura]).isEmpty {
            throw ErrorZer("Ya existe una unidad con la abreviatura «\(abreviatura)».")
        }
    }

    func crearUnidad(nombre: String, abreviatura: String) async throws -> Int {
        let ws = CharacterSet.whitespacesAndNewlines
        let n = nombre.trimmingCharacters(in: ws), a = abreviatura.trimmingCharacters(in: ws)
        return try con {
            try validarUnidad(n, a)
            return try db.correr("INSERT INTO unidades(nombre, abreviatura, uid, origen) VALUES (?, ?, ?, ?)",
                                 [n, a, uidLibre("unidades", uidMaestro("unidad", a)), origen])
        }
    }

    /// Si cambia la abreviatura, los productos que la usaban pasan a la nueva.
    func editarUnidad(id: Int, nombre: String, abreviatura: String) async throws {
        let ws = CharacterSet.whitespacesAndNewlines
        let n = nombre.trimmingCharacters(in: ws), a = abreviatura.trimmingCharacters(in: ws)
        try transaccion {
            try validarUnidad(n, a, salvoId: id)
            let antes = try db.consultar("SELECT abreviatura FROM unidades WHERE id = ?", [id]).first
                .flatMap { valorTexto($0["abreviatura"]) }
            try db.correr("UPDATE unidades SET nombre = ?, abreviatura = ? WHERE id = ?", [n, a, id])
            if let antes {
                try db.correr("UPDATE productos SET unidad = ? WHERE unidad = ? COLLATE NOCASE", [a, antes])
            }
        }
    }

    func eliminarUnidad(id: Int) async throws {
        try con {
            let usados = try db.entero("""
                SELECT COUNT(*) FROM productos p JOIN unidades u ON p.unidad = u.abreviatura COLLATE NOCASE
                WHERE u.id = ?
                """, [id]) ?? 0
            if usados > 0 {
                throw ErrorZer("No se puede eliminar: hay \(usados) producto(s) con esta unidad. "
                    + "Cambiales la unidad o eliminalos primero.")
            }
            try db.correr("DELETE FROM unidades WHERE id = ?", [id])
        }
    }

    // ------------------------------------------------------------------ monedas

    func monedas() async throws -> [Moneda] {
        try con { try db.consultar("SELECT * FROM monedas").map(Moneda.init(fila:)) }
            .sorted { compararTexto($0.nombre, $1.nombre) < 0 }
    }

    func monedaPredeterminada() async throws -> Moneda? {
        try con {
            try db.consultar("SELECT * FROM monedas ORDER BY predeterminada DESC, id LIMIT 1").first.map(Moneda.init(fila:))
        }
    }

    private func validarMoneda(_ codigo: String, _ nombre: String, _ simbolo: String, salvoId: Int? = nil) throws {
        if codigo.isEmpty { throw ErrorZer("Escribí el código de la moneda (por ejemplo PEN).") }
        if nombre.isEmpty { throw ErrorZer("Escribí el nombre de la moneda.") }
        if simbolo.isEmpty { throw ErrorZer("Escribí el símbolo de la moneda (por ejemplo S/).") }
        let r = try salvoId == nil
            ? db.consultar("SELECT id FROM monedas WHERE codigo = ?", [codigo])
            : db.consultar("SELECT id FROM monedas WHERE codigo = ? AND id <> ?", [codigo, salvoId])
        if !r.isEmpty { throw ErrorZer("Ya existe la moneda \(codigo).") }
    }

    private static func limpiarMoneda(_ c: String, _ n: String, _ s: String) -> (String, String, String) {
        let ws = CharacterSet.whitespacesAndNewlines
        return (c.trimmingCharacters(in: ws).uppercased(), n.trimmingCharacters(in: ws), s.trimmingCharacters(in: ws))
    }

    func crearMoneda(codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws -> Int {
        let (c, n, s) = BaseLocal.limpiarMoneda(codigo, nombre, simbolo)
        return try transaccion {
            try validarMoneda(c, n, s)
            if predeterminada { try db.correr("UPDATE monedas SET predeterminada = 0") }
            return try db.correr(
                "INSERT INTO monedas(codigo, nombre, simbolo, predeterminada, uid, origen) VALUES (?, ?, ?, ?, ?, ?)",
                [c, n, s, predeterminada ? 1 : 0, uidLibre("monedas", uidMaestro("moneda", c)), origen])
        }
    }

    func editarMoneda(id: Int, codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws {
        let (c, n, s) = BaseLocal.limpiarMoneda(codigo, nombre, simbolo)
        try transaccion {
            try validarMoneda(c, n, s, salvoId: id)
            if predeterminada {
                try db.correr("UPDATE monedas SET predeterminada = 0")
                try db.correr("UPDATE monedas SET codigo = ?, nombre = ?, simbolo = ?, predeterminada = 1 WHERE id = ?",
                              [c, n, s, id])
            } else {
                try db.correr("UPDATE monedas SET codigo = ?, nombre = ?, simbolo = ? WHERE id = ?", [c, n, s, id])
            }
        }
    }

    func marcarPredeterminada(id: Int) async throws {
        try transaccion {
            try db.correr("UPDATE monedas SET predeterminada = 0")
            try db.correr("UPDATE monedas SET predeterminada = 1 WHERE id = ?", [id])
        }
    }

    func eliminarMoneda(id: Int) async throws {
        try con {
            guard let f = try db.consultar("SELECT * FROM monedas WHERE id = ?", [id]).first else { return }
            if valorInt(f["predeterminada"]) == 1 {
                throw ErrorZer("Es la moneda predeterminada. Marcá otra como predeterminada antes de eliminarla.")
            }
            let usadas = try db.entero("SELECT COUNT(*) FROM compras WHERE moneda_id = ?", [id]) ?? 0
            if usadas > 0 { throw ErrorZer("No se puede eliminar: hay \(usadas) compra(s) registradas en esta moneda.") }
            try db.correr("DELETE FROM monedas WHERE id = ?", [id])
        }
    }

    // ------------------------------------------------------------------ planes

    private static let sqlPlanes = """
        SELECT pl.id, pl.nombre, pl.creado, pl.estado, pl.origen,
               (SELECT COUNT(*) FROM plan_items i WHERE i.plan_id = pl.id) AS items
        FROM planes pl
        """

    func planesActivos() async throws -> [Plan] {
        try con {
            try db.consultar("\(BaseLocal.sqlPlanes) WHERE pl.estado = 'activo' ORDER BY pl.creado DESC")
                .map(Plan.init(fila:))
        }
    }

    func plan(id: Int) async throws -> Plan? {
        try con { try db.consultar("\(BaseLocal.sqlPlanes) WHERE pl.id = ?", [id]).first.map(Plan.init(fila:)) }
    }

    func crearPlan(nombre: String?) async throws -> Int {
        try con {
            let t = (nombre ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let n = t.isEmpty ? "Plan del \(fecha(Date()))" : t
            return try db.correr("INSERT INTO planes(nombre, creado, estado, uid, origen) VALUES (?, ?, 'activo', ?, ?)",
                                 [n, BaseLocal.ahora(), nuevoUid(), origen])
        }
    }

    func renombrarPlan(id: Int, nombre: String) async throws {
        try con {
            let n = try limpio(nombre, "del plan")
            try db.correr("UPDATE planes SET nombre = ? WHERE id = ?", [n, id])
        }
    }

    func eliminarPlan(id: Int) async throws {
        try con {
            let enUso = try db.consultar("SELECT id FROM compras WHERE plan_id = ? AND estado = 'abierta'", [id])
            if !enUso.isEmpty {
                throw ErrorZer("Este plan se está usando en la compra abierta. Cerrala o cancelala primero.")
            }
            try db.correr("DELETE FROM planes WHERE id = ?", [id])
        }
    }

    private static func ordenItems(_ a: Item, _ b: Item) -> Int {
        let t = compararTexto(a.tipo, b.tipo)
        return t != 0 ? t : compararTexto(a.producto, b.producto)
    }

    func itemsPlan(planId: Int) async throws -> [Item] {
        try con {
            try db.consultar("""
                SELECT i.id, i.producto_id, p.nombre AS producto, t.nombre AS tipo, p.unidad,
                       i.cantidad, i.tienda_id, ti.nombre AS tienda, i.descripcion, i.origen
                FROM plan_items i
                JOIN productos p ON p.id = i.producto_id
                JOIN tipos t ON t.id = p.tipo_id
                LEFT JOIN tiendas ti ON ti.id = i.tienda_id
                WHERE i.plan_id = ?
                """, [planId]).map(Item.init(fila:))
        }.sorted { BaseLocal.ordenItems($0, $1) < 0 }
    }

    /// Agrega productos al plan (los que ya estaban se ignoran). Devuelve cuántos se agregaron.
    func agregarAPlan(planId: Int, productoIds: [Int], tiendaId: Int?) async throws -> Int {
        try transaccion {
            let ya = Set(try db.consultar("SELECT producto_id FROM plan_items WHERE plan_id = ?", [planId])
                .compactMap { valorInt($0["producto_id"]) })
            var agregados = 0
            var vistos = Set<Int>()
            for id in productoIds where !ya.contains(id) && vistos.insert(id).inserted {
                try db.correr("INSERT INTO plan_items(plan_id, producto_id, cantidad, tienda_id, uid, origen) VALUES (?, ?, 1, ?, ?, ?)",
                              [planId, id, tiendaId, nuevoUid(), origen])
                try sumarACompraAbierta(planId: planId, productoId: id)
                agregados += 1
            }
            return agregados
        }
    }

    /// Si el plan se está comprando (compra abierta), lo que se le agrega también entra en esa compra.
    private func sumarACompraAbierta(planId: Int, productoId: Int) throws {
        try db.correr("""
            INSERT INTO compra_items(compra_id, producto_id, cantidad, tienda_id, descripcion, comprado, planeado, uid, origen)
            SELECT c.id, i.producto_id, i.cantidad, i.tienda_id, i.descripcion, 0, 1, lower(hex(randomblob(16))), i.origen
            FROM plan_items i JOIN compras c ON c.plan_id = i.plan_id AND c.estado = 'abierta'
            WHERE i.plan_id = ? AND i.producto_id = ?
              AND NOT EXISTS (SELECT 1 FROM compra_items x WHERE x.compra_id = c.id AND x.producto_id = i.producto_id)
            """, [planId, productoId])
    }

    /// Un cambio en un renglón del plan se refleja en su compra abierta, si aún no se marcó como comprado.
    private func reflejarEnCompraAbierta(itemId: Int, campo: String, valor: Any?) throws {
        try db.correr("""
            UPDATE compra_items SET \(campo) = ? WHERE comprado = 0 AND id IN (
              SELECT x.id FROM plan_items i
              JOIN compras c ON c.plan_id = i.plan_id AND c.estado = 'abierta'
              JOIN compra_items x ON x.compra_id = c.id AND x.producto_id = i.producto_id
              WHERE i.id = ?)
            """, [valor, itemId])
    }

    private func cambiarItemPlan(_ itemId: Int, _ campo: String, _ valor: Any?) throws {
        try transaccion {
            try db.correr("UPDATE plan_items SET \(campo) = ? WHERE id = ?", [valor, itemId])
            try reflejarEnCompraAbierta(itemId: itemId, campo: campo, valor: valor)
        }
    }

    func cambiarCantidadPlan(itemId: Int, cantidad: Double) async throws {
        if cantidad <= 0 { throw ErrorZer("La cantidad debe ser mayor que cero.") }
        try cambiarItemPlan(itemId, "cantidad", cantidad)
    }

    func cambiarTiendaPlan(itemId: Int, tiendaId: Int?) async throws {
        try cambiarItemPlan(itemId, "tienda_id", tiendaId)
    }

    func cambiarDescripcionPlan(itemId: Int, descripcion: String) async throws {
        try cambiarItemPlan(itemId, "descripcion", descripcion.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func quitarDePlan(itemId: Int) async throws {
        try con { try db.correr("DELETE FROM plan_items WHERE id = ?", [itemId]) }
    }

    // ------------------------------------------------------------------ compras

    private static let sqlCompras = """
        SELECT c.id, c.numero, c.plan_id, pl.nombre AS plan_nombre, c.fecha, c.estado, c.cerrada, c.total, c.origen,
               c.archivada, c.moneda_id, m.simbolo AS moneda_simbolo, m.codigo AS moneda_codigo,
               (SELECT COUNT(*) FROM compra_items i WHERE i.compra_id = c.id) AS items,
               (SELECT COUNT(*) FROM compra_items i WHERE i.compra_id = c.id AND i.comprado = 1) AS comprados
        FROM compras c LEFT JOIN planes pl ON pl.id = c.plan_id
        LEFT JOIN monedas m ON m.id = c.moneda_id
        """

    /// La compra en curso (solo puede haber una a la vez).
    func compraAbierta() async throws -> Compra? {
        try con {
            try db.consultar("\(BaseLocal.sqlCompras) WHERE c.estado = 'abierta' ORDER BY c.id LIMIT 1")
                .first.map(Compra.init(fila:))
        }
    }

    func compra(id: Int) async throws -> Compra? {
        try con { try db.consultar("\(BaseLocal.sqlCompras) WHERE c.id = ?", [id]).first.map(Compra.init(fila:)) }
    }

    func comprasCerradas() async throws -> [Compra] {
        try con {
            try db.consultar("\(BaseLocal.sqlCompras) WHERE c.estado = 'cerrada' ORDER BY c.id DESC").map(Compra.init(fila:))
        }
    }

    /// Empieza una compra con la fecha de hoy, copiando los productos del plan elegido (o vacía).
    func iniciarCompra(planId: Int?, fecha: Date?, monedaId: Int?) async throws -> Int {
        if try await compraAbierta() != nil {
            throw ErrorZer("Ya hay una compra abierta. Cerrala o cancelala antes de empezar otra.")
        }
        let moneda: Int?
        if let monedaId { moneda = monedaId } else { moneda = try await monedaPredeterminada()?.id }
        return try transaccion {
            let numero = (try db.entero("SELECT COALESCE(MAX(numero), 0) FROM compras") ?? 0) + 1
            let id = try db.correr(
                "INSERT INTO compras(numero, plan_id, moneda_id, fecha, estado, total, uid, origen) VALUES (?, ?, ?, ?, 'abierta', 0, ?, ?)",
                [numero, planId, moneda, isoLocal(fecha ?? Date()), nuevoUid(), origen])
            if let planId {
                // Cada renglón conserva el equipo donde se planeó.
                try db.correr("""
                    INSERT INTO compra_items(compra_id, producto_id, cantidad, tienda_id, descripcion, comprado, planeado,
                                             uid, origen)
                    SELECT ?, producto_id, cantidad, tienda_id, descripcion, 0, 1, lower(hex(randomblob(16))), origen
                    FROM plan_items WHERE plan_id = ?
                    """, [id, planId])
            }
            return id
        }
    }

    func cambiarFechaCompra(compraId: Int, fecha: Date) async throws {
        try con { try db.correr("UPDATE compras SET fecha = ? WHERE id = ?", [isoLocal(fecha), compraId]) }
    }

    func cambiarMonedaCompra(compraId: Int, monedaId: Int) async throws {
        try con { try db.correr("UPDATE compras SET moneda_id = ? WHERE id = ?", [monedaId, compraId]) }
    }

    /// Descarta la compra abierta (el plan queda como estaba).
    func cancelarCompra(compraId: Int) async throws {
        try con { try db.correr("DELETE FROM compras WHERE id = ? AND estado = 'abierta'", [compraId]) }
    }

    /// Archiva (o desarchiva) una compra cerrada: el Historial la oculta (salvo «Ver archivadas»). No se borra nada.
    /// v1.29.0: se sincroniza; entre dos equipos gana el cambio más reciente (archivada_cambio).
    func archivarCompra(compraId: Int, archivada: Bool) async throws {
        let n = try con {
            try db.cambiar("UPDATE compras SET archivada = ?, archivada_cambio = ? WHERE id = ? AND estado = 'cerrada'",
                           [archivada ? 1 : 0, BaseLocal.ahoraUtc(), compraId])
        }
        if n == 0 { throw ErrorZer("Solo se pueden archivar compras cerradas.") }
    }

    func itemsCompra(compraId: Int) async throws -> [Item] {
        // Primero lo planeado; dentro de cada grupo, por tienda, tipo y producto.
        try con {
            try db.consultar("""
                SELECT i.id, i.producto_id, p.nombre AS producto, t.nombre AS tipo, p.unidad,
                       i.cantidad, i.tienda_id, ti.nombre AS tienda, i.precio, i.comprado, i.planeado,
                       i.descripcion, i.origen
                FROM compra_items i
                JOIN productos p ON p.id = i.producto_id
                JOIN tipos t ON t.id = p.tipo_id
                LEFT JOIN tiendas ti ON ti.id = i.tienda_id
                WHERE i.compra_id = ?
                """, [compraId]).map(Item.init(fila:))
        }.sorted { a, b in
            if a.planeado != b.planeado { return a.planeado }
            let t = compararTexto(a.tienda ?? "~", b.tienda ?? "~")
            return (t != 0 ? t : BaseLocal.ordenItems(a, b)) < 0
        }
    }

    /// Agrega productos no planeados a la compra. Devuelve cuántos se agregaron.
    func agregarACompra(compraId: Int, productoIds: [Int]) async throws -> Int {
        try transaccion {
            let ya = Set(try db.consultar("SELECT producto_id FROM compra_items WHERE compra_id = ?", [compraId])
                .compactMap { valorInt($0["producto_id"]) })
            var agregados = 0
            var vistos = Set<Int>()
            for id in productoIds where !ya.contains(id) && vistos.insert(id).inserted {
                try db.correr("""
                    INSERT INTO compra_items(compra_id, producto_id, cantidad, comprado, planeado, uid, origen)
                    VALUES (?, ?, 1, 0, 0, ?, ?)
                    """, [compraId, id, nuevoUid(), origen])
                agregados += 1
            }
            return agregados
        }
    }

    func marcarComprado(itemId: Int, comprado: Bool) async throws {
        try con { try db.correr("UPDATE compra_items SET comprado = ? WHERE id = ?", [comprado ? 1 : 0, itemId]) }
    }

    func cambiarPrecio(itemId: Int, precio: Double?) async throws {
        if let precio, precio < 0 { throw ErrorZer("El precio no puede ser negativo.") }
        try con { try db.correr("UPDATE compra_items SET precio = ? WHERE id = ?", [precio, itemId]) }
    }

    func cambiarCantidadCompra(itemId: Int, cantidad: Double) async throws {
        if cantidad <= 0 { throw ErrorZer("La cantidad debe ser mayor que cero.") }
        try con { try db.correr("UPDATE compra_items SET cantidad = ? WHERE id = ?", [cantidad, itemId]) }
    }

    func cambiarTiendaCompra(itemId: Int, tiendaId: Int?) async throws {
        try con { try db.correr("UPDATE compra_items SET tienda_id = ? WHERE id = ?", [tiendaId, itemId]) }
    }

    func quitarDeCompra(itemId: Int) async throws {
        try con { try db.correr("DELETE FROM compra_items WHERE id = ?", [itemId]) }
    }

    private func total(_ compraId: Int) throws -> Double {
        let f = try db.consultar(
            "SELECT COALESCE(SUM(precio), 0) AS t FROM compra_items WHERE compra_id = ? AND comprado = 1", [compraId])
        return valorDouble(f.first?["t"]) ?? 0
    }

    /// Suma de los precios de los productos marcados como comprados.
    func totalMarcado(compraId: Int) async throws -> Double { try con { try total(compraId) } }

    /// Cuántos productos de la compra no se marcaron como comprados.
    func pendientes(compraId: Int) async throws -> Int {
        try con { try db.entero("SELECT COUNT(*) FROM compra_items WHERE compra_id = ? AND comprado = 0", [compraId]) ?? 0 }
    }

    /// Cierra la compra: graba la fecha de cierre y el total gastado (suma de precios de lo comprado),
    /// da por ejecutado el plan de origen y, si se pide, pasa lo no comprado a un plan nuevo.
    func cerrarCompra(compraId: Int, pendientesAPlanNuevo: Bool) async throws -> CierreCompra {
        try transaccion {
            guard let c = try db.consultar("SELECT * FROM compras WHERE id = ?", [compraId]).first else {
                throw ErrorZer("La compra no existe.")
            }
            if valorTexto(c["estado"]) != "abierta" { throw ErrorZer("La compra ya estaba cerrada.") }
            let planId = valorInt(c["plan_id"])
            let numero = valorInt(c["numero"]) ?? compraId
            let t = try total(compraId)
            try db.correr("UPDATE compras SET estado = 'cerrada', cerrada = ?, total = ? WHERE id = ?",
                          [BaseLocal.ahora(), t, compraId])
            if let planId { try db.correr("UPDATE planes SET estado = 'ejecutado' WHERE id = ?", [planId]) }

            var planNuevoId: Int?
            if pendientesAPlanNuevo {
                let faltan = try db.entero("SELECT COUNT(*) FROM compra_items WHERE compra_id = ? AND comprado = 0",
                                           [compraId]) ?? 0
                if faltan > 0 {
                    let nuevo = try db.correr(
                        "INSERT INTO planes(nombre, creado, estado, uid, origen) VALUES (?, ?, 'activo', ?, ?)",
                        ["Pendientes de \(numeroCompra(numero))", BaseLocal.ahora(), nuevoUid(), origen])
                    try db.correr("""
                        INSERT INTO plan_items(plan_id, producto_id, cantidad, tienda_id, descripcion, uid, origen)
                        SELECT ?, i.producto_id, i.cantidad, i.tienda_id, i.descripcion, lower(hex(randomblob(16))), ?
                        FROM compra_items i JOIN productos p ON p.id = i.producto_id
                        WHERE i.compra_id = ? AND i.comprado = 0 AND p.activo = 1
                        """, [nuevo, origen, compraId])
                    planNuevoId = nuevo
                }
            }
            return CierreCompra(compraId: compraId, total: t, planNuevoId: planNuevoId)
        }
    }

    // ------------------------------------------------------------------ sincronización

    /// Todos los datos de este equipo para mandar a otro (ver zercompras/contrato/LEEME.md, «Sincronizar»).
    /// Las compras van solo cerradas (la abierta se sincroniza cuando se cierra).
    func exportar() async throws -> [String: Any] {
        try con {
            [
                "version": 1,
                "tipos": try db.consultar("SELECT uid, nombre, origen FROM tipos ORDER BY id"),
                "tiendas": try db.consultar("SELECT uid, nombre, origen FROM tiendas ORDER BY id"),
                "monedas": try db.consultar(
                    "SELECT uid, codigo, nombre, simbolo, predeterminada, origen FROM monedas ORDER BY id"),
                "unidades": try db.consultar("SELECT uid, nombre, abreviatura, origen FROM unidades ORDER BY id"),
                "productos": try db.consultar("""
                    SELECT p.uid, p.nombre, t.uid AS tipo_uid, p.unidad, p.activo, p.origen
                    FROM productos p JOIN tipos t ON t.id = p.tipo_id ORDER BY p.id
                    """),
                "planes": try db.consultar("SELECT uid, nombre, creado, estado, origen FROM planes ORDER BY id"),
                "plan_items": try db.consultar("""
                    SELECT i.uid, pl.uid AS plan_uid, p.uid AS producto_uid, i.cantidad, ti.uid AS tienda_uid, i.descripcion,
                           i.origen
                    FROM plan_items i JOIN planes pl ON pl.id = i.plan_id JOIN productos p ON p.id = i.producto_id
                    LEFT JOIN tiendas ti ON ti.id = i.tienda_id ORDER BY i.id
                    """),
                "compras": try db.consultar("""
                    SELECT c.uid, c.numero, pl.uid AS plan_uid, c.fecha, c.estado, c.cerrada, c.total, m.uid AS moneda_uid,
                           c.origen, c.archivada, c.archivada_cambio
                    FROM compras c LEFT JOIN planes pl ON pl.id = c.plan_id LEFT JOIN monedas m ON m.id = c.moneda_id
                    WHERE c.estado = 'cerrada' ORDER BY c.id
                    """),
                "compra_items": try db.consultar("""
                    SELECT i.uid, c.uid AS compra_uid, p.uid AS producto_uid, i.cantidad, ti.uid AS tienda_uid, i.precio,
                           i.comprado, i.planeado, i.descripcion, i.origen
                    FROM compra_items i JOIN compras c ON c.id = i.compra_id JOIN productos p ON p.id = i.producto_id
                    LEFT JOIN tiendas ti ON ti.id = i.tienda_id
                    WHERE c.estado = 'cerrada' ORDER BY i.id
                    """),
            ] as [String: Any]
        }
    }

    /// Suma a esta base lo que traiga [paquete] y no esté acá. No cambia ni borra nada de lo que ya hay:
    /// los maestros se reconocen por su uid o por su nombre (código en monedas), lo demás por su uid.
    /// Única excepción: un plan que en el otro equipo ya se compró (ejecutado) queda ejecutado también acá.
    /// Devuelve cuántas filas se agregaron de cada tabla y el total.
    func importar(paquete: [String: Any]) async throws -> [String: Int] {
        func filas(_ t: String) -> [[String: Any]] { (paquete[t] as? [Any])?.compactMap { $0 as? [String: Any] } ?? [] }
        var agregados: [String: Int] = [:]
        for t in tablasSincronizadas { agregados[t] = 0 }
        // uid del otro equipo → id de esta base (los maestros pueden coincidir por nombre con otro uid).
        var mapa: [String: [String: Int]] = [:]
        for t in tablasSincronizadas { mapa[t] = [:] }
        var completados = 0
        var archivados = 0 // v1.29.0: compras que cambiaron de archivada/desarchivada por un cambio más reciente

        func uid(_ f: [String: Any], _ k: String = "uid") -> String? { f[k] as? String }
        func texto(_ f: [String: Any], _ k: String) -> String { (f[k] as? String) ?? "" }
        func idPorUid(_ tabla: String, _ u: String?) throws -> Int? {
            guard let u else { return nil }
            if let ya = mapa[tabla]?[u] { return ya }
            let id = try db.entero("SELECT id FROM \(tabla) WHERE uid = ?", [u])
            if let id { mapa[tabla]?[u] = id }
            return id
        }
        func idPor(_ tabla: String, _ campo: String, _ valor: Any?) throws -> Int? {
            guard let valor, !(valor is NSNull) else { return nil }
            return try db.entero("SELECT id FROM \(tabla) WHERE \(campo) = ?", [valor])
        }
        /// Maestro ya existente (por uid o por [campo]): lo anota en el mapa y devuelve true.
        func yaEsta(_ t: String, _ f: [String: Any], _ campo: String) throws -> Bool {
            if try idPorUid(t, uid(f)) != nil { return true }
            guard let id = try idPor(t, campo, f[campo]) else { return false }
            if let u = uid(f) { mapa[t]?[u] = id }
            return true
        }
        func sumar(_ t: String) { agregados[t, default: 0] += 1 }

        try transaccion {
            for t in ["tipos", "tiendas"] {
                for f in filas(t) {
                    if try yaEsta(t, f, "nombre") { continue }
                    try db.correr("INSERT INTO \(t)(nombre, uid, origen) VALUES (?, ?, ?)",
                                  [texto(f, "nombre"), uid(f), texto(f, "origen")])
                    sumar(t)
                }
            }
            for f in filas("monedas") {
                if try yaEsta("monedas", f, "codigo") { continue }
                // La moneda predeterminada de cada equipo no cambia al sincronizar.
                try db.correr("INSERT INTO monedas(codigo, nombre, simbolo, predeterminada, uid, origen) VALUES (?, ?, ?, 0, ?, ?)",
                              [texto(f, "codigo"), texto(f, "nombre"), texto(f, "simbolo"), uid(f), texto(f, "origen")])
                sumar("monedas")
            }
            for f in filas("unidades") {
                if try yaEsta("unidades", f, "abreviatura") || yaEsta("unidades", f, "nombre") { continue }
                try db.correr("INSERT INTO unidades(nombre, abreviatura, uid, origen) VALUES (?, ?, ?, ?)",
                              [texto(f, "nombre"), texto(f, "abreviatura"), uid(f), texto(f, "origen")])
                sumar("unidades")
            }
            for f in filas("productos") {
                if try yaEsta("productos", f, "nombre") { continue }
                guard let tipo = try idPorUid("tipos", uid(f, "tipo_uid")) else { continue }
                try db.correr("INSERT INTO productos(nombre, tipo_id, unidad, activo, uid, origen) VALUES (?, ?, ?, ?, ?, ?)",
                              [texto(f, "nombre"), tipo, try unidadDelMaestro(texto(f, "unidad"), origen: texto(f, "origen")),
                               valorInt(f["activo"]) ?? 1, uid(f), texto(f, "origen")])
                sumar("productos")
            }
            for f in filas("planes") {
                if let ya = try idPorUid("planes", uid(f)) {
                    if texto(f, "estado") == "ejecutado" {
                        try db.correr("UPDATE planes SET estado = 'ejecutado' WHERE id = ?", [ya])
                    }
                    continue
                }
                try db.correr("INSERT INTO planes(nombre, creado, estado, uid, origen) VALUES (?, ?, ?, ?, ?)",
                              [texto(f, "nombre"), texto(f, "creado"), texto(f, "estado"), uid(f), texto(f, "origen")])
                sumar("planes")
            }
            for f in filas("plan_items") {
                let planId = try idPorUid("planes", uid(f, "plan_uid"))
                let prodId = try idPorUid("productos", uid(f, "producto_uid"))
                // El mismo renglón (por uid, o el mismo producto en el mismo plan): solo se completan los datos que
                // acá están vacíos (tienda y descripción); nunca se pisa lo que ya hay.
                var ya = try idPorUid("plan_items", uid(f))
                if ya == nil, let planId, let prodId {
                    ya = try db.entero("SELECT id FROM plan_items WHERE plan_id = ? AND producto_id = ?", [planId, prodId])
                }
                if let ya {
                    if let tienda = try idPorUid("tiendas", uid(f, "tienda_uid")),
                       try db.cambiar("UPDATE plan_items SET tienda_id = ? WHERE id = ? AND tienda_id IS NULL", [tienda, ya]) > 0 {
                        completados += 1
                        try reflejarEnCompraAbierta(itemId: ya, campo: "tienda_id", valor: tienda)
                    }
                    let descripcion = texto(f, "descripcion").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !descripcion.isEmpty,
                       try db.cambiar("UPDATE plan_items SET descripcion = ? WHERE id = ? AND descripcion = ''",
                                      [descripcion, ya]) > 0 {
                        completados += 1
                        try reflejarEnCompraAbierta(itemId: ya, campo: "descripcion", valor: descripcion)
                    }
                    continue
                }
                guard let planId, let prodId else { continue }
                try db.correr("""
                    INSERT INTO plan_items(plan_id, producto_id, cantidad, tienda_id, descripcion, uid, origen)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """, [planId, prodId, valorDouble(f["cantidad"]) ?? 1, try idPorUid("tiendas", uid(f, "tienda_uid")),
                         texto(f, "descripcion"), uid(f), texto(f, "origen")])
                try sumarACompraAbierta(planId: planId, productoId: prodId)
                sumar("plan_items")
            }
            let monedaPred = try db.entero("SELECT id FROM monedas ORDER BY predeterminada DESC, id LIMIT 1")
            for f in filas("compras") {
                if texto(f, "estado") != "cerrada" { continue }
                let archivada = ((f["archivada"] as? Bool) ?? (valorInt(f["archivada"]) == 1)) ? 1 : 0
                let cambio = (f["archivada_cambio"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                if let ya = try idPorUid("compras", uid(f)) {
                    // v1.29.0: la compra ya está; solo se trae su archivada/desarchivada si ese cambio es más reciente.
                    guard let cambio else { continue }
                    let local = try db.consultar("SELECT archivada, archivada_cambio FROM compras WHERE id = ?", [ya]).first
                    if let cambioLocal = valorTexto(local?["archivada_cambio"]), cambio <= cambioLocal { continue }
                    try db.correr("UPDATE compras SET archivada = ?, archivada_cambio = ? WHERE id = ?", [archivada, cambio, ya])
                    if (valorInt(local?["archivada"]) ?? 0) != archivada { archivados += 1 }
                    continue
                }
                try db.correr("""
                    INSERT INTO compras(numero, plan_id, fecha, estado, cerrada, total, moneda_id, uid, origen,
                                        archivada, archivada_cambio)
                    VALUES (?, ?, ?, 'cerrada', ?, ?, ?, ?, ?, ?, ?)
                    """, [valorInt(f["numero"]), try idPorUid("planes", uid(f, "plan_uid")), texto(f, "fecha"),
                         f["cerrada"] as? String, valorDouble(f["total"]) ?? 0,
                         try idPorUid("monedas", uid(f, "moneda_uid")) ?? monedaPred, uid(f), texto(f, "origen"),
                         archivada, cambio])
                sumar("compras")
            }
            for f in filas("compra_items") {
                if try idPorUid("compra_items", uid(f)) != nil { continue }
                guard let compraId = try idPorUid("compras", uid(f, "compra_uid")),
                      let prodId = try idPorUid("productos", uid(f, "producto_uid")) else { continue }
                if try !db.consultar("SELECT 1 FROM compra_items WHERE compra_id = ? AND producto_id = ?", [compraId, prodId]).isEmpty {
                    continue
                }
                try db.correr("""
                    INSERT INTO compra_items(compra_id, producto_id, cantidad, tienda_id, precio, comprado, planeado,
                                             descripcion, uid, origen)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """, [compraId, prodId, valorDouble(f["cantidad"]) ?? 1, try idPorUid("tiendas", uid(f, "tienda_uid")),
                         valorDouble(f["precio"]), valorInt(f["comprado"]) ?? 0, valorInt(f["planeado"]) ?? 1,
                         texto(f, "descripcion"), uid(f), texto(f, "origen")])
                sumar("compra_items")
            }
        }
        agregados["completados"] = completados
        agregados["archivados"] = archivados
        agregados["total"] = agregados.values.reduce(0, +)
        return agregados
    }

    /// Lo que hace el equipo que recibe una sincronización (la Mac): suma lo que le mandan y devuelve todo lo
    /// suyo, para que el otro equipo sume lo que le falta. ["agregados": [...], "paquete": [...]]
    func sincronizar(paquete: [String: Any]) async throws -> [String: Any] {
        let agregados = try await importar(paquete: paquete)
        return ["agregados": agregados, "paquete": try await exportar()]
    }

}
