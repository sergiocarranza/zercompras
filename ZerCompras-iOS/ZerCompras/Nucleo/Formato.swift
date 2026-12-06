// Formatos de fecha, número de compra, cantidades y montos, y orden alfabético.
// Gemelo de zercompras/nucleo/lib/formato.dart (los casos de contrato/casos.json → "formatos" valen para los dos).
import Foundation

func dosDigitos(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

private let calendario = Calendar(identifier: .gregorian)

/// dd/mm/aaaa
func fecha(_ d: Date) -> String {
    let c = calendario.dateComponents(in: TimeZone.current, from: d)
    return "\(dosDigitos(c.day ?? 0))/\(dosDigitos(c.month ?? 0))/\(c.year ?? 0)"
}

/// dd/mm/aaaa hh:mm
func fechaHora(_ d: Date) -> String {
    let c = calendario.dateComponents(in: TimeZone.current, from: d)
    return "\(fecha(d)) \(dosDigitos(c.hour ?? 0)):\(dosDigitos(c.minute ?? 0))"
}

/// Compra # 0001
func numeroCompra(_ id: Int) -> String {
    let s = String(id)
    return "Compra # " + String(repeating: "0", count: max(0, 4 - s.count)) + s
}

/// 1234.5 -> "1,234.50"
func monto(_ v: Double) -> String {
    let negativo = v < 0
    let partes = String(format: "%.2f", abs(v)).split(separator: ".").map(String.init)
    let entero = Array(partes[0])
    var b = ""
    for (i, ch) in entero.enumerated() {
        if i > 0 && (entero.count - i) % 3 == 0 { b += "," }
        b.append(ch)
    }
    return (negativo ? "-" : "") + b + "." + (partes.count > 1 ? partes[1] : "00")
}

func montoConMoneda(_ v: Double, _ simbolo: String = "S/") -> String { "\(simbolo) \(monto(v))" }

/// 2.0 -> "2", 1.5 -> "1.5", 0.25 -> "0.25"
func cantidad(_ v: Double) -> String {
    if v == v.rounded() && abs(v) < 1e15 { return String(Int(v)) }
    var s = String(format: "%.3f", v)
    while s.hasSuffix("0") { s.removeLast() }
    return s
}

/// "2 kg", "3"
func cantidadConUnidad(_ v: Double, _ unidad: String) -> String {
    let u = unidad.trimmingCharacters(in: .whitespaces)
    return u.isEmpty ? cantidad(v) : "\(cantidad(v)) \(u)"
}

/// Lee un número escrito por el usuario: acepta coma o punto decimal. nil si no es válido.
func leerNumero(_ texto: String) -> Double? {
    let t = texto.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
    if t.isEmpty { return nil }
    let normal: String
    if t.contains(","), t.contains(".") {
        let ultimaComa = t.range(of: ",", options: .backwards)!.lowerBound
        let ultimoPunto = t.range(of: ".", options: .backwards)!.lowerBound
        normal = ultimaComa > ultimoPunto
            ? t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            : t.replacingOccurrences(of: ",", with: "")
    } else {
        normal = t.replacingOccurrences(of: ",", with: ".")
    }
    return Double(normal)
}

/// Texto en minúsculas y sin acentos, para buscar y ordenar alfabéticamente.
func sinAcentos(_ s: String) -> String {
    let de = Array("áàäâéèëêíìïîóòöôúùüûñçÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑÇ")
    let a = Array("aaaaeeeeiiiioooouuuuncAAAAEEEEIIIIOOOOUUUUNC")
    var b = ""
    for ch in s {
        if let i = de.firstIndex(of: ch) { b.append(a[i]) } else { b.append(ch) }
    }
    return b.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Compara como String.compareTo de Dart (unidades UTF-16).
private func compararUTF16(_ a: String, _ b: String) -> Int {
    let x = Array(a.utf16), y = Array(b.utf16)
    for (p, q) in zip(x, y) where p != q { return p < q ? -1 : 1 }
    return x.count == y.count ? 0 : (x.count < y.count ? -1 : 1)
}

/// Orden alfabético sin distinguir mayúsculas ni acentos (á junto a a, ñ junto a n). Devuelve -1, 0 o 1.
func compararTexto(_ a: String, _ b: String) -> Int {
    let r = compararUTF16(sinAcentos(a), sinAcentos(b))
    return r != 0 ? r : compararUTF16(a, b)
}

// Fechas en la base y en la API: ISO 8601 en hora local, como DateTime.toIso8601String() de Dart.
private let formatoIso: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.calendar = Calendar(identifier: .gregorian)
    f.timeZone = TimeZone.current
    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
    return f
}()

func isoLocal(_ d: Date) -> String { formatoIso.string(from: d) }

private let reIso = try! NSRegularExpression(
    pattern: #"^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d+))?)?(Z|[+-]\d{2}:?\d{2})?$"#)

/// Lee «2026-12-05T09:30:00», «…:00.123», «…:00.123456» o con «Z»/«+hh:mm».
func leerIso(_ s: String) -> Date? {
    let t = s.trimmingCharacters(in: .whitespaces)
    guard let m = reIso.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else {
        // Solo la fecha: «2026-12-05»
        let partes = t.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return nil }
        return calendario.date(from: DateComponents(timeZone: .current, year: partes[0], month: partes[1], day: partes[2]))
    }
    func g(_ i: Int) -> String? {
        let r = m.range(at: i)
        guard r.location != NSNotFound, let rr = Range(r, in: t) else { return nil }
        return String(t[rr])
    }
    var zona = TimeZone.current
    if let z = g(8) {
        if z == "Z" { zona = TimeZone(secondsFromGMT: 0)! } else {
            let signo = z.hasPrefix("-") ? -1 : 1
            let dig = z.dropFirst().replacingOccurrences(of: ":", with: "")
            let h = Int(dig.prefix(2)) ?? 0, mi = Int(dig.suffix(2)) ?? 0
            zona = TimeZone(secondsFromGMT: signo * (h * 3600 + mi * 60)) ?? .current
        }
    }
    var c = DateComponents()
    c.timeZone = zona
    c.year = Int(g(1)!); c.month = Int(g(2)!); c.day = Int(g(3)!)
    c.hour = Int(g(4)!); c.minute = Int(g(5)!); c.second = Int(g(6) ?? "0")
    if let fr = g(7) {
        let tres = (fr + "000000000").prefix(9)
        c.nanosecond = Int(tres)
    }
    return calendario.date(from: c)
}
