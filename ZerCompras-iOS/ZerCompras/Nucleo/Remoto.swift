// Cliente del servidor central (zercompras/servidor): cada método es un POST /api/<método> con JSON.
// Gemelo de zercompras/nucleo/lib/remoto.dart: mismos nombres de método y de argumentos.
import Foundation

final class Remoto: Almacen, @unchecked Sendable {
    /// Dirección del servidor, terminada en «/» (por ejemplo https://tipocambio.xxx.ts.net:8443/).
    let base: URL
    private let sesion: URLSession

    /// Equipo que manda los datos: viaja en el encabezado X-Origen y el servidor lo guarda en cada fila nueva.
    var origen = ""

    init(base: URL, espera: TimeInterval = 20) {
        self.base = base.absoluteString.hasSuffix("/") ? base : URL(string: base.absoluteString + "/")!
        let conf = URLSessionConfiguration.ephemeral
        conf.timeoutIntervalForRequest = espera
        conf.timeoutIntervalForResource = espera + 10
        sesion = URLSession(configuration: conf)
    }

    /// Arma la dirección a partir de lo que escribió el usuario («mi-mac.local» o «mi-mac.xxx.ts.net:8443»
    /// también valen). Sin esquema usa [esquema]; sin puerto y con http, [puerto] (3003, el de la Mac).
    static func leerDireccion(_ texto: String, esquema: String = "https", puerto: Int? = nil) -> URL? {
        var t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        if !t.contains("://") { t = esquema + "://" + t }
        guard var c = URLComponents(string: t), let host = c.host, !host.isEmpty,
              c.scheme == "http" || c.scheme == "https" else { return nil }
        if c.port == nil, let puerto, c.scheme == "http" { c.port = puerto }
        if !c.path.hasSuffix("/") { c.path += "/" }
        c.query = nil
        c.fragment = nil
        return c.url
    }

    /// Dirección de la Mac para sincronizar: sin esquema va por http y al puerto 3003.
    static func leerDireccionMac(_ texto: String) -> URL? { leerDireccion(texto, esquema: "http", puerto: 3003) }

    var descripcion: String {
        "Servidor central: \(base.host ?? "")\(base.port.map { ":\($0)" } ?? "")"
    }

    func cerrar() async { sesion.invalidateAndCancel() }

    /// Aviso de la Mac (GET /api/aviso; ver ServidorZer.aviso en Dart), o nil si no responde.
    func aviso() async -> Int? {
        var pedido = URLRequest(url: base.appendingPathComponent("api/aviso"))
        pedido.timeoutInterval = 4
        guard let (datos, respuesta) = try? await sesion.data(for: pedido),
              (respuesta as? HTTPURLResponse)?.statusCode == 200,
              let j = try? JSONSerialization.jsonObject(with: datos) as? [String: Any] else { return nil }
        return valorInt(j["aviso"])
    }

    /// Comprueba que la dirección responde y es un servidor de ZerShopping. Devuelve su versión.
    func probar() async throws -> String {
        let host = base.host ?? ""
        let resultado: (Data, URLResponse)
        do {
            var pedido = URLRequest(url: base.appendingPathComponent("api/version"))
            pedido.timeoutInterval = 8
            resultado = try await sesion.data(for: pedido)
        } catch {
            throw ErrorZer("No responde \(host). ¿Está encendido Tailscale en este equipo?")
        }
        let (datos, respuesta) = resultado
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        if codigo != 200 { throw ErrorZer("\(host) respondió \(codigo): no parece un servidor de ZerShopping.") }
        guard let j = try? JSONSerialization.jsonObject(with: datos) as? [String: Any],
              ["ZerCompras", "ZerShopping"].contains(j["app"] as? String ?? ""), let v = j["version"] as? String else {
            throw ErrorZer("\(host) no es un servidor de ZerShopping.")
        }
        return v
    }

    @discardableResult
    private func llamar(_ metodo: String, _ args: [String: Any] = [:]) async throws -> Any? {
        var pedido = URLRequest(url: base.appendingPathComponent("api/\(metodo)"))
        pedido.httpMethod = "POST"
        pedido.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        if !origen.isEmpty { pedido.setValue(origen, forHTTPHeaderField: "X-Origen") }
        pedido.httpBody = try JSONSerialization.data(withJSONObject: args)
        let resultado: (Data, URLResponse)
        do {
            resultado = try await sesion.data(for: pedido)
        } catch {
            throw ErrorZer("No se pudo conectar con el servidor central (\(base.host ?? "")). "
                + "Revisá la conexión a internet y que Tailscale esté encendido.")
        }
        let (datos, respuesta) = resultado
        var cuerpo: Any?
        if !datos.isEmpty { cuerpo = try? JSONSerialization.jsonObject(with: datos, options: [.fragmentsAllowed]) }
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        if codigo != 200 {
            let msg = (cuerpo as? [String: Any])?["error"] as? String
            throw ErrorZer(msg ?? "El servidor central respondió con un error (\(codigo)).")
        }
        let r = (cuerpo as? [String: Any])?["resultado"]
        return r is NSNull ? nil : r
    }

    private func filas(_ x: Any?) -> [Fila] { (x as? [Any])?.compactMap { $0 as? Fila } ?? [] }
    private func fila(_ x: Any?) -> Fila? { x as? Fila }
    private func entero(_ x: Any?) throws -> Int {
        guard let i = valorInt(x) else { throw ErrorZer("Respuesta inesperada del servidor central.") }
        return i
    }

    // Tipos
    func tipos() async throws -> [Tipo] { filas(try await llamar("tipos")).map(Tipo.init(fila:)) }
    func crearTipo(nombre: String) async throws -> Int { try entero(try await llamar("crearTipo", ["nombre": nombre])) }
    func renombrarTipo(id: Int, nombre: String) async throws { try await llamar("renombrarTipo", ["id": id, "nombre": nombre]) }
    func eliminarTipo(id: Int) async throws { try await llamar("eliminarTipo", ["id": id]) }

    // Tiendas
    func tiendas() async throws -> [Tienda] { filas(try await llamar("tiendas")).map(Tienda.init(fila:)) }
    func crearTienda(nombre: String) async throws -> Int { try entero(try await llamar("crearTienda", ["nombre": nombre])) }
    func renombrarTienda(id: Int, nombre: String) async throws { try await llamar("renombrarTienda", ["id": id, "nombre": nombre]) }
    func eliminarTienda(id: Int) async throws { try await llamar("eliminarTienda", ["id": id]) }

    // Productos
    func productos() async throws -> [Producto] { filas(try await llamar("productos")).map(Producto.init(fila:)) }
    func crearProducto(nombre: String, tipoId: Int, unidad: String) async throws -> Int {
        try entero(try await llamar("crearProducto", ["nombre": nombre, "tipoId": tipoId, "unidad": unidad]))
    }
    func editarProducto(id: Int, nombre: String, tipoId: Int, unidad: String) async throws {
        try await llamar("editarProducto", ["id": id, "nombre": nombre, "tipoId": tipoId, "unidad": unidad])
    }
    func eliminarProducto(id: Int) async throws { try await llamar("eliminarProducto", ["id": id]) }

    // Unidades
    func unidades() async throws -> [Unidad] { filas(try await llamar("unidades")).map(Unidad.init(fila:)) }
    func crearUnidad(nombre: String, abreviatura: String) async throws -> Int {
        try entero(try await llamar("crearUnidad", ["nombre": nombre, "abreviatura": abreviatura]))
    }
    func editarUnidad(id: Int, nombre: String, abreviatura: String) async throws {
        try await llamar("editarUnidad", ["id": id, "nombre": nombre, "abreviatura": abreviatura])
    }
    func eliminarUnidad(id: Int) async throws { try await llamar("eliminarUnidad", ["id": id]) }

    // Monedas
    func monedas() async throws -> [Moneda] { filas(try await llamar("monedas")).map(Moneda.init(fila:)) }
    func monedaPredeterminada() async throws -> Moneda? {
        fila(try await llamar("monedaPredeterminada")).map(Moneda.init(fila:))
    }
    func crearMoneda(codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws -> Int {
        try entero(try await llamar("crearMoneda",
            ["codigo": codigo, "nombre": nombre, "simbolo": simbolo, "predeterminada": predeterminada]))
    }
    func editarMoneda(id: Int, codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws {
        try await llamar("editarMoneda",
            ["id": id, "codigo": codigo, "nombre": nombre, "simbolo": simbolo, "predeterminada": predeterminada])
    }
    func marcarPredeterminada(id: Int) async throws { try await llamar("marcarPredeterminada", ["id": id]) }
    func eliminarMoneda(id: Int) async throws { try await llamar("eliminarMoneda", ["id": id]) }

    // Planes
    func planesActivos() async throws -> [Plan] { filas(try await llamar("planesActivos")).map(Plan.init(fila:)) }
    func plan(id: Int) async throws -> Plan? { fila(try await llamar("plan", ["id": id])).map(Plan.init(fila:)) }
    func crearPlan(nombre: String?) async throws -> Int {
        try entero(try await llamar("crearPlan", ["nombre": nulo(nombre)]))
    }
    func renombrarPlan(id: Int, nombre: String) async throws { try await llamar("renombrarPlan", ["id": id, "nombre": nombre]) }
    func eliminarPlan(id: Int) async throws { try await llamar("eliminarPlan", ["id": id]) }
    func itemsPlan(planId: Int) async throws -> [Item] {
        filas(try await llamar("itemsPlan", ["planId": planId])).map(Item.init(fila:))
    }
    func agregarAPlan(planId: Int, productoIds: [Int], tiendaId: Int?) async throws -> Int {
        try entero(try await llamar("agregarAPlan", ["planId": planId, "productoIds": productoIds, "tiendaId": nulo(tiendaId)]))
    }
    func cambiarCantidadPlan(itemId: Int, cantidad: Double) async throws {
        try await llamar("cambiarCantidadPlan", ["itemId": itemId, "cantidad": cantidad])
    }
    func cambiarTiendaPlan(itemId: Int, tiendaId: Int?) async throws {
        try await llamar("cambiarTiendaPlan", ["itemId": itemId, "tiendaId": nulo(tiendaId)])
    }
    func cambiarDescripcionPlan(itemId: Int, descripcion: String) async throws {
        try await llamar("cambiarDescripcionPlan", ["itemId": itemId, "descripcion": descripcion])
    }
    func quitarDePlan(itemId: Int) async throws { try await llamar("quitarDePlan", ["itemId": itemId]) }

    // Compras
    func compraAbierta() async throws -> Compra? { fila(try await llamar("compraAbierta")).map(Compra.init(fila:)) }
    func compra(id: Int) async throws -> Compra? { fila(try await llamar("compra", ["id": id])).map(Compra.init(fila:)) }
    func comprasCerradas() async throws -> [Compra] { filas(try await llamar("comprasCerradas")).map(Compra.init(fila:)) }
    func iniciarCompra(planId: Int?, fecha: Date?, monedaId: Int?) async throws -> Int {
        try entero(try await llamar("iniciarCompra",
            ["planId": nulo(planId), "fecha": nulo(fecha.map(isoLocal)), "monedaId": nulo(monedaId)]))
    }
    func cambiarFechaCompra(compraId: Int, fecha: Date) async throws {
        try await llamar("cambiarFechaCompra", ["compraId": compraId, "fecha": isoLocal(fecha)])
    }
    func cambiarMonedaCompra(compraId: Int, monedaId: Int) async throws {
        try await llamar("cambiarMonedaCompra", ["compraId": compraId, "monedaId": monedaId])
    }
    func cancelarCompra(compraId: Int) async throws { try await llamar("cancelarCompra", ["compraId": compraId]) }
    func archivarCompra(compraId: Int, archivada: Bool) async throws {
        try await llamar("archivarCompra", ["compraId": compraId, "archivada": archivada])
    }
    func itemsCompra(compraId: Int) async throws -> [Item] {
        filas(try await llamar("itemsCompra", ["compraId": compraId])).map(Item.init(fila:))
    }
    func agregarACompra(compraId: Int, productoIds: [Int]) async throws -> Int {
        try entero(try await llamar("agregarACompra", ["compraId": compraId, "productoIds": productoIds]))
    }
    func marcarComprado(itemId: Int, comprado: Bool) async throws {
        try await llamar("marcarComprado", ["itemId": itemId, "comprado": comprado])
    }
    func cambiarPrecio(itemId: Int, precio: Double?) async throws {
        try await llamar("cambiarPrecio", ["itemId": itemId, "precio": nulo(precio)])
    }
    func cambiarCantidadCompra(itemId: Int, cantidad: Double) async throws {
        try await llamar("cambiarCantidadCompra", ["itemId": itemId, "cantidad": cantidad])
    }
    func cambiarTiendaCompra(itemId: Int, tiendaId: Int?) async throws {
        try await llamar("cambiarTiendaCompra", ["itemId": itemId, "tiendaId": nulo(tiendaId)])
    }
    func quitarDeCompra(itemId: Int) async throws { try await llamar("quitarDeCompra", ["itemId": itemId]) }
    func totalMarcado(compraId: Int) async throws -> Double {
        valorDouble(try await llamar("totalMarcado", ["compraId": compraId])) ?? 0
    }
    func pendientes(compraId: Int) async throws -> Int {
        try entero(try await llamar("pendientes", ["compraId": compraId]))
    }
    func cerrarCompra(compraId: Int, pendientesAPlanNuevo: Bool) async throws -> CierreCompra {
        guard let f = fila(try await llamar("cerrarCompra",
            ["compraId": compraId, "pendientesAPlanNuevo": pendientesAPlanNuevo])) else {
            throw ErrorZer("Respuesta inesperada del servidor central.")
        }
        return CierreCompra(fila: f)
    }

    // Sincronización
    func exportar() async throws -> [String: Any] {
        guard let r = try await llamar("exportar") as? [String: Any] else { throw ErrorZer("Respuesta inesperada del servidor.") }
        return r
    }
    func importar(paquete: [String: Any]) async throws -> [String: Int] {
        guard let r = try await llamar("importar", ["paquete": paquete]) as? [String: Any] else {
            throw ErrorZer("Respuesta inesperada del servidor.")
        }
        return r.compactMapValues { valorInt($0) }
    }
    func sincronizar(paquete: [String: Any]) async throws -> [String: Any] {
        guard let r = try await llamar("sincronizar", ["paquete": paquete]) as? [String: Any] else {
            throw ErrorZer("Respuesta inesperada de la Mac al sincronizar.")
        }
        return r
    }
}
