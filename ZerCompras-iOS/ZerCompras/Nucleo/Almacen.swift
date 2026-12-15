// Lo que la app necesita de los datos, estén en este iPhone (BaseLocal) o en el servidor central (Remoto).
// Gemelo de zercompras/nucleo/lib/almacen.dart: mismos métodos, mismos argumentos y mismos mensajes.
import Foundation

/// Error con mensaje para mostrar al usuario.
struct ErrorZer: Error, LocalizedError, CustomStringConvertible {
    let mensaje: String
    init(_ mensaje: String) { self.mensaje = mensaje }
    var errorDescription: String? { mensaje }
    var description: String { mensaje }
}

protocol Almacen: AnyObject {
    /// «Datos de este equipo» o «Servidor central: …».
    var descripcion: String { get }
    func cerrar() async

    /// Equipo donde se ingresan los datos nuevos: «mac», «iphone», «ipad»… («» = sin dato).
    /// Cada fila lo guarda (campo «origen») y las pantallas lo muestran con un ícono.
    var origen: String { get set }

    // Tipos
    func tipos() async throws -> [Tipo]
    func crearTipo(nombre: String) async throws -> Int
    func renombrarTipo(id: Int, nombre: String) async throws
    func eliminarTipo(id: Int) async throws

    // Tiendas
    func tiendas() async throws -> [Tienda]
    func crearTienda(nombre: String) async throws -> Int
    func renombrarTienda(id: Int, nombre: String) async throws
    func eliminarTienda(id: Int) async throws

    // Productos
    func productos() async throws -> [Producto]
    func crearProducto(nombre: String, tipoId: Int, unidad: String) async throws -> Int
    func editarProducto(id: Int, nombre: String, tipoId: Int, unidad: String) async throws
    func eliminarProducto(id: Int) async throws

    // Unidades
    func unidades() async throws -> [Unidad]
    func crearUnidad(nombre: String, abreviatura: String) async throws -> Int
    func editarUnidad(id: Int, nombre: String, abreviatura: String) async throws
    func eliminarUnidad(id: Int) async throws

    // Monedas
    func monedas() async throws -> [Moneda]
    func monedaPredeterminada() async throws -> Moneda?
    func crearMoneda(codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws -> Int
    func editarMoneda(id: Int, codigo: String, nombre: String, simbolo: String, predeterminada: Bool) async throws
    func marcarPredeterminada(id: Int) async throws
    func eliminarMoneda(id: Int) async throws

    // Planes
    func planesActivos() async throws -> [Plan]
    func plan(id: Int) async throws -> Plan?
    func crearPlan(nombre: String?) async throws -> Int
    func renombrarPlan(id: Int, nombre: String) async throws
    func eliminarPlan(id: Int) async throws
    func itemsPlan(planId: Int) async throws -> [Item]
    func agregarAPlan(planId: Int, productoIds: [Int], tiendaId: Int?) async throws -> Int
    func cambiarCantidadPlan(itemId: Int, cantidad: Double) async throws
    func cambiarTiendaPlan(itemId: Int, tiendaId: Int?) async throws
    func cambiarDescripcionPlan(itemId: Int, descripcion: String) async throws
    func quitarDePlan(itemId: Int) async throws

    // Compras
    func compraAbierta() async throws -> Compra?
    func compra(id: Int) async throws -> Compra?
    func comprasCerradas() async throws -> [Compra]
    func iniciarCompra(planId: Int?, fecha: Date?, monedaId: Int?) async throws -> Int
    func cambiarFechaCompra(compraId: Int, fecha: Date) async throws
    func cambiarMonedaCompra(compraId: Int, monedaId: Int) async throws
    func cancelarCompra(compraId: Int) async throws
    func archivarCompra(compraId: Int, archivada: Bool) async throws
    func itemsCompra(compraId: Int) async throws -> [Item]
    func agregarACompra(compraId: Int, productoIds: [Int]) async throws -> Int
    func marcarComprado(itemId: Int, comprado: Bool) async throws
    func cambiarPrecio(itemId: Int, precio: Double?) async throws
    func cambiarCantidadCompra(itemId: Int, cantidad: Double) async throws
    func cambiarTiendaCompra(itemId: Int, tiendaId: Int?) async throws
    func quitarDeCompra(itemId: Int) async throws
    func totalMarcado(compraId: Int) async throws -> Double
    func pendientes(compraId: Int) async throws -> Int
    func cerrarCompra(compraId: Int, pendientesAPlanNuevo: Bool) async throws -> CierreCompra

    // Sincronización entre equipos (solo suma lo que falta de cada lado)
    func exportar() async throws -> [String: Any]
    func importar(paquete: [String: Any]) async throws -> [String: Int]
    /// Suma [paquete] y devuelve ["agregados": [...], "paquete": todo lo de este almacén].
    func sincronizar(paquete: [String: Any]) async throws -> [String: Any]
}
