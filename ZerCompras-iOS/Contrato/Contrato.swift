// Corredor del contrato (zercompras/contrato/casos.json) en Swift. Gemelo de zercompras/nucleo/lib/contrato.dart:
// el formato de los pasos y de las esperas está explicado allí.
import Foundation

struct FalloContrato: CustomStringConvertible {
    let caso: String
    let paso: Int
    let detalle: String
    var description: String { "«\(caso)» paso \(paso + 1): \(detalle)" }
}

private let refSimple = try! NSRegularExpression(pattern: #"^\$([A-Za-z_]\w*)(?:\.(\w+))?$"#)

private func esNulo(_ x: Any?) -> Bool { x == nil || x is NSNull }

private func nombreDe(_ fila: Any?) -> String? {
    guard let f = fila as? [String: Any] else { return nil }
    return (f["nombre"] as? String) ?? (f["producto"] as? String)
}

/// true si x es un booleano (de Swift o de JSON), no un número.
private func esBooleano(_ x: Any?) -> Bool {
    guard let n = x as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID()
}

private func numero(_ x: Any?) -> Double? {
    if x is String || esBooleano(x) { return nil }
    return valorDouble(x)
}

private func iguales(_ a: Any?, _ b: Any?) -> Bool {
    if esNulo(a) || esNulo(b) { return esNulo(a) && esNulo(b) }
    if let x = numero(a), let y = numero(b) { return abs(x - y) < 1e-6 }
    if let x = a as? [Any], let y = b as? [Any] {
        return x.count == y.count && zip(x, y).allSatisfy { iguales($0, $1) }
    }
    if let x = a as? String, let y = b as? String { return x == y }
    if esBooleano(a), esBooleano(b), let x = a as? Bool, let y = b as? Bool { return x == y }
    return false
}

private func texto(_ x: Any?) -> String {
    if esNulo(x) { return "null" }
    if JSONSerialization.isValidJSONObject([x!]),
       let d = try? JSONSerialization.data(withJSONObject: x!, options: [.fragmentsAllowed, .sortedKeys]),
       let s = String(data: d, encoding: .utf8) { return s }
    return "\(x!)"
}

final class CorredorContrato {
    let almacen: Almacen
    var vars: [String: Any] = [:]

    init(_ almacen: Almacen) { self.almacen = almacen }

    private func idPorNombre(_ metodo: String, _ nombre: String, campo: String = "nombre",
                             args: [String: Any] = [:]) async throws -> Int {
        let filas = (try await ejecutar(almacen, metodo, args) as? [Any]) ?? []
        for f in filas {
            if let f = f as? [String: Any], f[campo] as? String == nombre, let id = valorInt(f["id"]) { return id }
        }
        throw ErrorZer("No encontré «\(nombre)» en \(metodo)")
    }

    func resolver(_ v: Any?) async throws -> Any {
        if let s = v as? String {
            let r = NSRange(s.startIndex..., in: s)
            guard let m = refSimple.firstMatch(in: s, range: r) else { return s }
            let nombre = String(s[Range(m.range(at: 1), in: s)!])
            guard var x = vars[nombre] else { throw ErrorZer("Variable sin definir: \(nombre)") }
            if m.range(at: 2).location != NSNotFound {
                let campo = String(s[Range(m.range(at: 2), in: s)!])
                return (x as? [String: Any])?[campo] ?? NSNull()
            }
            if let f = x as? [String: Any] { x = f["id"] ?? NSNull() }
            return x
        }
        if let l = v as? [Any] {
            var r: [Any] = []
            for e in l { r.append(try await resolver(e)) }
            return r
        }
        if let d = v as? [String: Any] {
            if d.count == 1, let primero = d.first {
                let arg = primero.value
                switch primero.key {
                case "$producto": return try await idPorNombre("productos", arg as! String)
                case "$tipo": return try await idPorNombre("tipos", arg as! String)
                case "$tienda": return try await idPorNombre("tiendas", arg as! String)
                case "$plan": return try await idPorNombre("planesActivos", arg as! String)
                case "$moneda": return try await idPorNombre("monedas", arg as! String, campo: "codigo")
                case "$itemPlan":
                    let l = arg as! [Any]
                    return try await idPorNombre("itemsPlan", l[1] as! String, campo: "producto",
                                                 args: ["planId": try await resolver(l[0])])
                case "$itemCompra":
                    let l = arg as! [Any]
                    return try await idPorNombre("itemsCompra", l[1] as! String, campo: "producto",
                                                 args: ["compraId": try await resolver(l[0])])
                default: break
                }
            }
            var r: [String: Any] = [:]
            for (k, e) in d { r[k] = try await resolver(e) }
            return r
        }
        return v ?? NSNull()
    }

    private func campos(_ fila: Any?, _ campos: [String: Any]) async throws -> String? {
        guard let f = fila as? [String: Any] else { return "se esperaba una fila y llegó \(texto(fila))" }
        for (k, esperado) in campos.sorted(by: { $0.key < $1.key }) {
            let real = f[k]
            if let e = esperado as? String, e == "*" {
                if esNulo(real) { return "«\(k)» debía tener valor" }
            } else if let e = esperado as? String, e.hasPrefix("~") {
                let prefijo = String(e.dropFirst())
                guard let r = real as? String, r.hasPrefix(prefijo) else {
                    return "«\(k)» = \(texto(real)), debía empezar con «\(prefijo)»"
                }
            } else {
                let r = try await resolver(esperado)
                if !iguales(real, r) { return "«\(k)» = \(texto(real)), se esperaba \(texto(r))" }
            }
        }
        return nil
    }

    func verificar(_ resultado: Any, _ espera: [String: Any]) async throws -> String? {
        var r = resultado
        if let de = espera["de"] as? String {
            for clave in de.split(separator: ".").map(String.init) {
                guard let d = r as? [String: Any], let v = d[clave] else { return "el resultado no tiene «\(de)»" }
                r = v
            }
        }
        if let v = espera["valor"] {
            let e = try await resolver(v)
            if !iguales(r, e) { return "resultado \(texto(r)), se esperaba \(texto(e))" }
        }
        if espera["nulo"] as? Bool == true, !esNulo(r) { return "se esperaba nulo y llegó \(texto(r))" }
        let lista = r as? [Any]
        let nombres = (lista ?? []).map { nombreDe($0) ?? "" }
        if let largo = valorInt(espera["largo"]), (lista?.count ?? -1) != largo {
            return "largo \(lista?.count ?? -1), se esperaba \(largo)"
        }
        if let esperados = espera["nombres"] as? [String], nombres != esperados {
            return "nombres \(nombres), se esperaba \(esperados)"
        }
        if let orden = espera["orden"] as? [String] {
            var desde = -1
            for x in orden {
                guard let i = nombres.firstIndex(of: x), i > desde else { return "orden incorrecto: «\(x)» en \(nombres)" }
                desde = i
            }
        }
        for x in (espera["contiene"] as? [String]) ?? [] where !nombres.contains(x) { return "falta «\(x)» en \(nombres)" }
        for x in (espera["noContiene"] as? [String]) ?? [] where nombres.contains(x) { return "sobra «\(x)» en \(nombres)" }
        if let buscar = espera["buscar"] as? String {
            guard let fila = (lista ?? []).first(where: { nombreDe($0) == buscar }) else {
                return "no está «\(buscar)» en \(nombres)"
            }
            return try await campos(fila, (espera["campos"] as? [String: Any]) ?? [:])
        }
        if let primero = espera["primero"] as? [String: Any] {
            guard let f = lista?.first else { return "lista vacía" }
            return try await campos(f, primero)
        }
        if let c = espera["campos"] as? [String: Any] { return try await campos(r, c) }
        return nil
    }
}

/// Corre los formatos del contrato. Devuelve los fallos.
func correrFormatos(_ contrato: [String: Any]) -> [String] {
    var fallos: [String] = []
    for c in (contrato["formatos"] as? [[String: Any]]) ?? [] {
        let f = c["f"] as? String ?? ""
        let a = c["args"] as? [Any] ?? []
        func n(_ i: Int) -> Double { valorDouble(a[i]) ?? .nan }
        func s(_ i: Int) -> String { a[i] as? String ?? "" }
        let r: Any?
        switch f {
        case "fecha": r = leerIso(s(0)).map(fecha)
        case "numeroCompra": r = numeroCompra(valorInt(a[0]) ?? 0)
        case "monto": r = monto(n(0))
        case "montoConMoneda": r = montoConMoneda(n(0), s(1))
        case "cantidad": r = cantidad(n(0))
        case "cantidadConUnidad": r = cantidadConUnidad(n(0), s(1))
        case "leerNumero": r = leerNumero(s(0))
        case "sinAcentos": r = sinAcentos(s(0))
        case "compararTexto": r = compararTexto(s(0), s(1))
        default: r = "función desconocida"
        }
        if !iguales(r, c["sale"]) { fallos.append("formato \(f)(\(a)) = \(texto(r)), se esperaba \(texto(c["sale"]))") }
    }
    return fallos
}

/// Corre todos los casos sobre [almacen] (una base nueva). Devuelve los fallos.
func correrCasos(_ almacen: Almacen, _ contrato: [String: Any]) async -> [FalloContrato] {
    let c = CorredorContrato(almacen)
    var fallos: [FalloContrato] = []
    for caso in (contrato["casos"] as? [[String: Any]]) ?? [] {
        let nombre = caso["nombre"] as? String ?? "?"
        let pasos = caso["pasos"] as? [[String: Any]] ?? []
        for (i, p) in pasos.enumerated() {
            do {
                if let o = p["origen"] as? String {
                    almacen.origen = o
                    continue
                }
                if let v = p["definir"] as? String {
                    c.vars[v] = try await c.resolver(p["como"])
                    continue
                }
                let metodo = p["llamar"] as? String ?? ""
                let args = (try await c.resolver(p["args"] ?? [String: Any]())) as? [String: Any] ?? [:]
                let espera = p["espera"] as? [String: Any] ?? [:]
                let r: Any
                do {
                    r = try await ejecutar(almacen, metodo, args)
                } catch let e as ErrorZer {
                    if let esperado = espera["error"] as? String, e.mensaje.contains(esperado) { continue }
                    fallos.append(FalloContrato(caso: nombre, paso: i, detalle: "\(metodo) falló: \(e.mensaje)"))
                    continue
                }
                if let e = espera["error"] {
                    fallos.append(FalloContrato(caso: nombre, paso: i,
                                                detalle: "\(metodo) debía fallar con «\(e)» y devolvió \(texto(r))"))
                    continue
                }
                if let g = p["guardar"] as? String { c.vars[g] = r }
                if let f = try await c.verificar(r, espera) {
                    fallos.append(FalloContrato(caso: nombre, paso: i, detalle: "\(metodo): \(f)"))
                }
            } catch {
                fallos.append(FalloContrato(caso: nombre, paso: i, detalle: "error del corredor: \(error)"))
            }
        }
    }
    return fallos
}
