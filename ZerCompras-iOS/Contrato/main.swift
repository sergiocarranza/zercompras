// Corre zercompras/contrato/casos.json con el núcleo Swift de la app (sin Xcode, con swiftc).
//   contrato-swift <casos.json>                       formatos + casos sobre una base SQLite nueva en memoria
//   contrato-swift <casos.json> --servidor <dirección> casos con el cliente Swift contra un servidor Dart nuevo
// Lo arma y lo corre zercompras/contrato/probar.sh.
import Foundation

let argumentos = CommandLine.arguments
guard argumentos.count >= 2, let datos = FileManager.default.contents(atPath: argumentos[1]),
      let contrato = try? JSONSerialization.jsonObject(with: datos) as? [String: Any] else {
    print("Uso: contrato-swift <casos.json> [--servidor <dirección>]")
    exit(2)
}

var fallos: [String] = []
let almacen: Almacen
if let i = argumentos.firstIndex(of: "--servidor"), i + 1 < argumentos.count {
    guard let url = Remoto.leerDireccion(argumentos[i + 1]) else { print("Dirección inválida"); exit(2) }
    let remoto = Remoto(base: url)
    do {
        let v = try await remoto.probar()
        if v != Version.numero { fallos.append("el servidor tiene la versión \(v) y Swift la \(Version.numero)") }
    } catch {
        print("No responde el servidor: \(error)")
        exit(1)
    }
    almacen = remoto
    print("Swift (cliente) → servidor \(url.absoluteString)")
} else {
    fallos += correrFormatos(contrato)
    almacen = try BaseLocal(ruta: ":memory:")
    print("Swift (base local en memoria)")
}

fallos += await correrCasos(almacen, contrato).map(\.description)
await almacen.cerrar()

let total = (contrato["casos"] as? [[String: Any]])?.reduce(0) { $0 + (($1["pasos"] as? [Any])?.count ?? 0) } ?? 0
if fallos.isEmpty {
    print("  OK: \(total) pasos\(argumentos.contains("--servidor") ? "" : " y \((contrato["formatos"] as? [Any])?.count ?? 0) formatos")")
    exit(0)
}
for f in fallos { print("  FALLA \(f)") }
print("  \(fallos.count) diferencia(s) con el contrato")
exit(1)
