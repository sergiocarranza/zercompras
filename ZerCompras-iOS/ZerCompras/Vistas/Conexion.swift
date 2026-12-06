// Los datos de este iPhone/iPad y la sincronización con la Mac (igual que lib/datos/conexion.dart de Flutter).
// Cada equipo trabaja con su propia base. La Mac (con ZerCompras abierta) es el punto de encuentro: este equipo le
// manda lo que ella no tiene y se trae lo que le falta («Sincronizar»). Solo se suma; no se pisa ni se borra nada.
import Foundation
import SwiftUI
import UIKit

@MainActor
final class Conexion: ObservableObject {
    private static let claveMac = "direccion_mac"
    private static let claveUltima = "ultima_sincronizacion"

    @Published private(set) var almacen: Almacen?
    @Published private(set) var error: String?
    /// Cambia cada vez que cambian los datos por una sincronización (para recargar las pantallas).
    @Published private(set) var generacion = 0
    @Published private(set) var sincronizando = false

    /// Almacén en uso (la app lo muestra solo cuando ya está abierto).
    var repo: Almacen { almacen! }

    /// «iphone», «ipad» o «mac» (la app de iPad corriendo en una Mac). Queda guardado en cada dato que se ingresa acá.
    static func origenDeEsteEquipo() -> String {
        if ProcessInfo.processInfo.isiOSAppOnMac { return "mac" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
    }

    var direccionMac: URL? {
        Remoto.leerDireccionMac(UserDefaults.standard.string(forKey: Conexion.claveMac) ?? "")
    }

    var ultimaSincronizacion: Date? { UserDefaults.standard.object(forKey: Conexion.claveUltima) as? Date }

    func guardarDireccionMac(_ u: URL?) {
        if let u { UserDefaults.standard.set(u.absoluteString, forKey: Conexion.claveMac) }
        else { UserDefaults.standard.removeObject(forKey: Conexion.claveMac) }
    }

    /// Abre la base de este equipo.
    func abrir() async {
        do {
            let b = try BaseLocal.deLaApp()
            b.origen = Conexion.origenDeEsteEquipo()
            almacen = b
            error = nil
            generacion += 1
        } catch {
            almacen = nil
            self.error = "No se pudieron abrir los datos: \(error.localizedDescription)"
        }
    }

    /// Manda a la Mac lo que ella no tiene y suma acá lo que falta. Devuelve cuánto se sumó de cada lado.
    func sincronizar(direccion: URL? = nil) async throws -> (aca: Int, enMac: Int) {
        guard let local = almacen else { throw ErrorZer("Los datos de este equipo no están abiertos.") }
        guard let u = direccion ?? direccionMac else {
            throw ErrorZer("Falta la dirección de la Mac (Maestros → Sincronizar).")
        }
        sincronizando = true
        defer { sincronizando = false }
        let mac = Remoto(base: u, espera: 40)
        mac.origen = local.origen
        defer { Task { await mac.cerrar() } }
        do {
            _ = try await mac.probar()
        } catch {
            throw ErrorZer("No responde la Mac (\(u.host ?? "")). Revisá que ZerCompras esté abierta en la Mac y que "
                + "este equipo esté en la misma red Wi-Fi (o con Tailscale encendido).")
        }
        let r = try await mac.sincronizar(paquete: try await local.exportar())
        let aca = try await local.importar(paquete: (r["paquete"] as? [String: Any]) ?? [:])
        let enMac = valorInt((r["agregados"] as? [String: Any])?["total"]) ?? 0
        UserDefaults.standard.set(Date(), forKey: Conexion.claveUltima)
        generacion += 1
        return (aca["total"] ?? 0, enMac)
    }
}

/// «Sincronizado con la Mac: 3 datos nuevos acá y 2 en la Mac.»
func textoResultado(_ r: (aca: Int, enMac: Int)) -> String {
    if r.aca == 0 && r.enMac == 0 { return "Sincronizado con la Mac: ya estaba todo igual." }
    func n(_ x: Int) -> String { x == 1 ? "1 dato nuevo" : "\(x) datos nuevos" }
    return "Sincronizado con la Mac: \(n(r.aca)) acá y \(n(r.enMac)) en la Mac."
}
