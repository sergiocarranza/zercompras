// Modelos de ZerShopping. Cada uno se arma desde una fila (de SQLite o del JSON de la API) y se convierte
// de vuelta con `fila`, con las mismas claves que zercompras/nucleo/lib/modelos.dart.
import Foundation

typealias Fila = [String: Any]

// Lectura tolerante de valores (SQLite da Int/Double/String/NSNull; JSON da NSNumber/String/NSNull).
func valorInt(_ x: Any?) -> Int? {
    switch x {
    case let v as Int: return v
    case let v as Int64: return Int(v)
    case let v as Double: return Int(v)
    case let v as NSNumber: return v.intValue
    default: return nil
    }
}

func valorDouble(_ x: Any?) -> Double? {
    switch x {
    case let v as Double: return v
    case let v as Int: return Double(v)
    case let v as Int64: return Double(v)
    case let v as NSNumber: return v.doubleValue
    default: return nil
    }
}

func valorTexto(_ x: Any?) -> String? { x as? String }

func valorFecha(_ x: Any?) -> Date? { (x as? String).flatMap(leerIso) }

/// nil → NSNull (para JSON).
func nulo(_ x: Any?) -> Any { x ?? NSNull() }

struct Tipo: Identifiable, Hashable {
    let id: Int
    let nombre: String
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        nombre = valorTexto(f["nombre"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
    }
    var fila: Fila { ["id": id, "nombre": nombre, "origen": origen] }
}

struct Tienda: Identifiable, Hashable {
    let id: Int
    let nombre: String
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        nombre = valorTexto(f["nombre"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
    }
    var fila: Fila { ["id": id, "nombre": nombre, "origen": origen] }
}

struct Unidad: Identifiable, Hashable {
    let id: Int
    let nombre: String
    let abreviatura: String
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        nombre = valorTexto(f["nombre"]) ?? ""
        abreviatura = valorTexto(f["abreviatura"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
    }
    var fila: Fila { ["id": id, "nombre": nombre, "abreviatura": abreviatura, "origen": origen] }
}

struct Moneda: Identifiable, Hashable {
    let id: Int
    let codigo: String
    let nombre: String
    let simbolo: String
    let predeterminada: Bool
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        codigo = valorTexto(f["codigo"]) ?? ""
        nombre = valorTexto(f["nombre"]) ?? ""
        simbolo = valorTexto(f["simbolo"]) ?? ""
        predeterminada = valorInt(f["predeterminada"]) == 1
        origen = valorTexto(f["origen"]) ?? ""
    }
    var fila: Fila {
        ["id": id, "codigo": codigo, "nombre": nombre, "simbolo": simbolo, "predeterminada": predeterminada ? 1 : 0,
         "origen": origen]
    }
}

struct Producto: Identifiable, Hashable {
    let id: Int
    let nombre: String
    let tipoId: Int
    let tipoNombre: String
    let unidad: String
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        nombre = valorTexto(f["nombre"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
        tipoId = valorInt(f["tipo_id"]) ?? 0
        tipoNombre = valorTexto(f["tipo_nombre"]) ?? ""
        unidad = valorTexto(f["unidad"]) ?? ""
    }
    var fila: Fila {
        ["id": id, "nombre": nombre, "tipo_id": tipoId, "tipo_nombre": tipoNombre, "unidad": unidad, "origen": origen]
    }
}

struct Plan: Identifiable, Hashable {
    let id: Int
    let nombre: String
    let creado: Date
    let estado: String // "activo" | "ejecutado"
    let cantidadItems: Int
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        nombre = valorTexto(f["nombre"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
        creado = valorFecha(f["creado"]) ?? Date()
        estado = valorTexto(f["estado"]) ?? "activo"
        cantidadItems = valorInt(f["items"]) ?? 0
    }
    var fila: Fila {
        ["id": id, "nombre": nombre, "creado": isoLocal(creado), "estado": estado, "items": cantidadItems, "origen": origen]
    }
}

/// Un renglón de un plan o de una compra.
struct Item: Identifiable, Hashable {
    let id: Int
    let productoId: Int
    let producto: String
    let tipo: String
    let unidad: String
    var cantidad: Double
    var tiendaId: Int?
    var tienda: String?
    // Solo para compras:
    var precio: Double?
    var comprado: Bool
    let planeado: Bool
    /// Nota libre del renglón (marca, tamaño…); se escribe al planear y pasa a la compra.
    var descripcion: String
    /// Equipo donde se agregó el renglón.
    let origen: String
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        productoId = valorInt(f["producto_id"]) ?? 0
        producto = valorTexto(f["producto"]) ?? ""
        tipo = valorTexto(f["tipo"]) ?? ""
        unidad = valorTexto(f["unidad"]) ?? ""
        cantidad = valorDouble(f["cantidad"]) ?? 1
        tiendaId = valorInt(f["tienda_id"])
        tienda = valorTexto(f["tienda"])
        precio = valorDouble(f["precio"])
        comprado = (valorInt(f["comprado"]) ?? 0) == 1
        planeado = (valorInt(f["planeado"]) ?? 1) == 1
        descripcion = valorTexto(f["descripcion"]) ?? ""
        origen = valorTexto(f["origen"]) ?? ""
    }
    var fila: Fila {
        [
            "id": id, "producto_id": productoId, "producto": producto, "tipo": tipo, "unidad": unidad,
            "cantidad": cantidad, "tienda_id": nulo(tiendaId), "tienda": nulo(tienda), "precio": nulo(precio),
            "comprado": comprado ? 1 : 0, "planeado": planeado ? 1 : 0,
            "descripcion": descripcion, "origen": origen,
        ]
    }
}

struct Compra: Identifiable, Hashable {
    let id: Int
    /// Número para mostrar («Compra # 0001»): viaja con la compra a los otros equipos.
    let numero: Int
    let origen: String
    let planId: Int?
    let planNombre: String?
    let fecha: Date
    let estado: String // "abierta" | "cerrada"
    let cerrada: Date?
    let total: Double
    let cantidadItems: Int
    let cantidadComprados: Int
    let monedaId: Int?
    let monedaSimbolo: String
    let monedaCodigo: String
    /// Archivada: el Historial la oculta (v1.24.0).
    let archivada: Bool
    init(fila f: Fila) {
        id = valorInt(f["id"]) ?? 0
        numero = valorInt(f["numero"]) ?? id
        origen = valorTexto(f["origen"]) ?? ""
        planId = valorInt(f["plan_id"])
        planNombre = valorTexto(f["plan_nombre"])
        fecha = valorFecha(f["fecha"]) ?? Date()
        estado = valorTexto(f["estado"]) ?? "abierta"
        cerrada = valorFecha(f["cerrada"])
        total = valorDouble(f["total"]) ?? 0
        cantidadItems = valorInt(f["items"]) ?? 0
        cantidadComprados = valorInt(f["comprados"]) ?? 0
        monedaId = valorInt(f["moneda_id"])
        monedaSimbolo = valorTexto(f["moneda_simbolo"]) ?? "S/"
        monedaCodigo = valorTexto(f["moneda_codigo"]) ?? "PEN"
        archivada = (f["archivada"] as? Bool) ?? (valorInt(f["archivada"]) == 1)
    }
    var fila: Fila {
        [
            "id": id, "plan_id": nulo(planId), "plan_nombre": nulo(planNombre), "fecha": isoLocal(fecha),
            "estado": estado, "cerrada": nulo(cerrada.map(isoLocal)), "total": total, "items": cantidadItems,
            "comprados": cantidadComprados, "moneda_id": nulo(monedaId), "moneda_simbolo": monedaSimbolo,
            "moneda_codigo": monedaCodigo, "numero": numero, "origen": origen, "archivada": archivada,
        ]
    }
}

/// Resultado de cerrar una compra.
struct CierreCompra: Hashable {
    let compraId: Int
    let total: Double
    let planNuevoId: Int?
    init(compraId: Int, total: Double, planNuevoId: Int?) {
        self.compraId = compraId
        self.total = total
        self.planNuevoId = planNuevoId
    }
    init(fila f: Fila) {
        compraId = valorInt(f["compra_id"]) ?? 0
        total = valorDouble(f["total"]) ?? 0
        planNuevoId = valorInt(f["plan_nuevo_id"])
    }
    var fila: Fila { ["compra_id": compraId, "total": total, "plan_nuevo_id": nulo(planNuevoId)] }
}
