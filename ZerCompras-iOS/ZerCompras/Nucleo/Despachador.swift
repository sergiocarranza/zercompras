// La API de ZerShopping en Swift: método + argumentos JSON → Almacen → resultado JSON.
// Gemelo de zercompras/nucleo/lib/api.dart (mismos nombres de método y de argumentos, mismo JSON de salida).
// Lo usa el corredor del contrato (Contrato/) para comprobar que Swift y Dart hacen lo mismo.
// Cada método va en su propio case con el nombre entre comillas (contrato/sincronizar.mjs los cuenta).
import Foundation

private struct Args {
    let a: [String: Any]
    let metodo: String
    private func falta(_ k: String) -> ErrorZer { ErrorZer("Datos inválidos para \(metodo).") }
    func i(_ k: String) throws -> Int { guard let v = valorInt(a[k]) else { throw falta(k) }; return v }
    func io(_ k: String) -> Int? { a[k] is NSNull ? nil : valorInt(a[k]) }
    func d(_ k: String) throws -> Double { guard let v = valorDouble(a[k]) else { throw falta(k) }; return v }
    func dOpc(_ k: String) -> Double? { a[k] is NSNull ? nil : valorDouble(a[k]) }
    func s(_ k: String) -> String { (a[k] as? String) ?? "" }
    func sOpc(_ k: String) -> String? { a[k] as? String }
    func b(_ k: String) -> Bool { (a[k] as? Bool) ?? (valorInt(a[k]) == 1) }
    func lista(_ k: String) -> [Int] { ((a[k] as? [Any]) ?? []).compactMap(valorInt) }
    func f(_ k: String) -> Date? { (a[k] as? String).flatMap(leerIso) }
    func m(_ k: String) throws -> [String: Any] { guard let v = a[k] as? [String: Any] else { throw falta(k) }; return v }
}

/// Ejecuta [metodo] sobre [x] con los argumentos [a] y devuelve el resultado listo para JSON (NSNull si no hay).
func ejecutar(_ x: Almacen, _ metodo: String, _ a: [String: Any]) async throws -> Any {
    let p = Args(a: a, metodo: metodo)
    switch metodo {
    case "tipos": return try await x.tipos().map(\.fila)
    case "crearTipo": return try await x.crearTipo(nombre: p.s("nombre"))
    case "renombrarTipo": try await x.renombrarTipo(id: p.i("id"), nombre: p.s("nombre"))
    case "eliminarTipo": try await x.eliminarTipo(id: p.i("id"))
    case "tiendas": return try await x.tiendas().map(\.fila)
    case "crearTienda": return try await x.crearTienda(nombre: p.s("nombre"))
    case "renombrarTienda": try await x.renombrarTienda(id: p.i("id"), nombre: p.s("nombre"))
    case "eliminarTienda": try await x.eliminarTienda(id: p.i("id"))
    case "productos": return try await x.productos().map(\.fila)
    case "crearProducto":
        return try await x.crearProducto(nombre: p.s("nombre"), tipoId: p.i("tipoId"), unidad: p.s("unidad"))
    case "editarProducto":
        try await x.editarProducto(id: p.i("id"), nombre: p.s("nombre"), tipoId: p.i("tipoId"), unidad: p.s("unidad"))
    case "eliminarProducto": try await x.eliminarProducto(id: p.i("id"))
    case "unidades": return try await x.unidades().map(\.fila)
    case "crearUnidad": return try await x.crearUnidad(nombre: p.s("nombre"), abreviatura: p.s("abreviatura"))
    case "editarUnidad": try await x.editarUnidad(id: p.i("id"), nombre: p.s("nombre"), abreviatura: p.s("abreviatura"))
    case "eliminarUnidad": try await x.eliminarUnidad(id: p.i("id"))
    case "monedas": return try await x.monedas().map(\.fila)
    case "monedaPredeterminada": return nulo(try await x.monedaPredeterminada()?.fila)
    case "crearMoneda":
        return try await x.crearMoneda(codigo: p.s("codigo"), nombre: p.s("nombre"), simbolo: p.s("simbolo"),
                                       predeterminada: p.b("predeterminada"))
    case "editarMoneda":
        try await x.editarMoneda(id: p.i("id"), codigo: p.s("codigo"), nombre: p.s("nombre"), simbolo: p.s("simbolo"),
                                 predeterminada: p.b("predeterminada"))
    case "marcarPredeterminada": try await x.marcarPredeterminada(id: p.i("id"))
    case "eliminarMoneda": try await x.eliminarMoneda(id: p.i("id"))
    case "planesActivos": return try await x.planesActivos().map(\.fila)
    case "plan": return nulo(try await x.plan(id: p.i("id"))?.fila)
    case "crearPlan": return try await x.crearPlan(nombre: p.sOpc("nombre"))
    case "renombrarPlan": try await x.renombrarPlan(id: p.i("id"), nombre: p.s("nombre"))
    case "eliminarPlan": try await x.eliminarPlan(id: p.i("id"))
    case "itemsPlan": return try await x.itemsPlan(planId: p.i("planId")).map(\.fila)
    case "agregarAPlan":
        return try await x.agregarAPlan(planId: p.i("planId"), productoIds: p.lista("productoIds"), tiendaId: p.io("tiendaId"))
    case "cambiarCantidadPlan": try await x.cambiarCantidadPlan(itemId: p.i("itemId"), cantidad: p.d("cantidad"))
    case "cambiarTiendaPlan": try await x.cambiarTiendaPlan(itemId: p.i("itemId"), tiendaId: p.io("tiendaId"))
    case "cambiarDescripcionPlan": try await x.cambiarDescripcionPlan(itemId: p.i("itemId"), descripcion: p.s("descripcion"))
    case "quitarDePlan": try await x.quitarDePlan(itemId: p.i("itemId"))
    case "compraAbierta": return nulo(try await x.compraAbierta()?.fila)
    case "compra": return nulo(try await x.compra(id: p.i("id"))?.fila)
    case "comprasCerradas": return try await x.comprasCerradas().map(\.fila)
    case "iniciarCompra":
        return try await x.iniciarCompra(planId: p.io("planId"), fecha: p.f("fecha"), monedaId: p.io("monedaId"))
    case "cambiarFechaCompra":
        guard let f = p.f("fecha") else { throw ErrorZer("Datos inválidos para \(metodo).") }
        try await x.cambiarFechaCompra(compraId: p.i("compraId"), fecha: f)
    case "cambiarMonedaCompra": try await x.cambiarMonedaCompra(compraId: p.i("compraId"), monedaId: p.i("monedaId"))
    case "cancelarCompra": try await x.cancelarCompra(compraId: p.i("compraId"))
    case "archivarCompra": try await x.archivarCompra(compraId: p.i("compraId"), archivada: p.b("archivada"))
    case "itemsCompra": return try await x.itemsCompra(compraId: p.i("compraId")).map(\.fila)
    case "agregarACompra": return try await x.agregarACompra(compraId: p.i("compraId"), productoIds: p.lista("productoIds"))
    case "marcarComprado": try await x.marcarComprado(itemId: p.i("itemId"), comprado: p.b("comprado"))
    case "cambiarPrecio": try await x.cambiarPrecio(itemId: p.i("itemId"), precio: p.dOpc("precio"))
    case "cambiarCantidadCompra": try await x.cambiarCantidadCompra(itemId: p.i("itemId"), cantidad: p.d("cantidad"))
    case "cambiarTiendaCompra": try await x.cambiarTiendaCompra(itemId: p.i("itemId"), tiendaId: p.io("tiendaId"))
    case "quitarDeCompra": try await x.quitarDeCompra(itemId: p.i("itemId"))
    case "totalMarcado": return try await x.totalMarcado(compraId: p.i("compraId"))
    case "pendientes": return try await x.pendientes(compraId: p.i("compraId"))
    case "cerrarCompra":
        return try await x.cerrarCompra(compraId: p.i("compraId"), pendientesAPlanNuevo: p.b("pendientesAPlanNuevo")).fila
    case "exportar": return try await x.exportar()
    case "importar": return try await x.importar(paquete: p.m("paquete"))
    case "sincronizar": return try await x.sincronizar(paquete: p.m("paquete"))
    default:
        throw ErrorZer("Método desconocido: \(metodo)")
    }
    return NSNull()
}
