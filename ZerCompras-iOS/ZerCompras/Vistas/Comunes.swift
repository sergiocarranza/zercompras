// Piezas compartidas por varias pantallas (como lib/pantallas/comunes.dart de Flutter).
import SwiftUI

// Colores de los íconos, por función (todos los íconos van de color). Gemelo en Flutter: lib/pantallas/colores_iconos.dart.
enum ColorIcono {
    static let agregar = Color(red: 0.180, green: 0.490, blue: 0.196)   // ＋, confirmar, listo (verde)
    static let borrar = Color(red: 0.827, green: 0.184, blue: 0.184)   // eliminar, quitar (rojo)
    static let ver = Color(red: 0.082, green: 0.396, blue: 0.753)   // ojo, desplegar (azul)
    static let sincronizar = Color(red: 0.008, green: 0.533, blue: 0.820)   // ↻, conexión (celeste)
    static let tienda = Color(red: 0.937, green: 0.424, blue: 0.000)   // tiendas (naranja)
    static let categoria = Color(red: 0.482, green: 0.122, blue: 0.635)   // categorías (morado)
    static let unidad = Color(red: 0.000, green: 0.514, blue: 0.561)   // unidades (verde azulado)
    static let moneda = Color(red: 0.976, green: 0.659, blue: 0.145)   // monedas (ámbar)
    static let producto = Color(red: 0.263, green: 0.627, blue: 0.278)   // productos, carrito (verde claro)
    static let planear = Color(red: 0.118, green: 0.533, blue: 0.898)   // pestaña Planear (azul; v1.28.0)
    static let nota = Color(red: 0.224, green: 0.286, blue: 0.671)   // planes, descripciones (índigo)
    static let recibo = Color(red: 0.427, green: 0.298, blue: 0.255)   // historial (marrón)
    static let mover = Color(red: 0.557, green: 0.141, blue: 0.667)   // cambiar de tienda (violeta)
    static let fecha = Color(red: 0.761, green: 0.094, blue: 0.357)   // fechas (fucsia)
    static let info = Color(red: 0.329, green: 0.431, blue: 0.478)   // ajustes, información, flechas (gris azulado)
    static let estrella = Color(red: 1.000, green: 0.702, blue: 0.000)   // predeterminada (dorado)
}


/// Mensaje centrado para listas vacías.
struct Vacio: View {
    let icono: String
    let texto: String
    var boton: String? = nil
    var accion: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icono).font(.system(size: 48)).foregroundStyle(Color.accentColor)
            Text(texto).multilineTextAlignment(.center).foregroundStyle(.secondary)
            // Para agregar algo siempre se usa el «＋» (sin texto); [boton] queda como descripción para VoiceOver.
            if let boton, let accion {
                Button(action: accion) { Image(systemName: "plus.circle.fill").font(.system(size: 44)).foregroundStyle(ColorIcono.agregar) }
                    .accessibilityLabel(boton)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Selector de tienda compacto (incluye «Sin tienda»).
struct SelectorTienda: View {
    let tiendas: [Tienda]
    let tiendaId: Int?
    let alCambiar: (Int?) -> Void

    var body: some View {
        let nombre = tiendas.first { $0.id == tiendaId }?.nombre ?? "Sin tienda"
        Menu {
            Button("Sin tienda") { alCambiar(nil) }
            ForEach(tiendas) { t in Button(t.nombre) { alCambiar(t.id) } }
        } label: {
            HStack(spacing: 4) {
                IconoTienda(tamano: 16)
                Text(nombre).lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2).foregroundStyle(ColorIcono.info)
            }
            .font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(tiendaId == nil ? Color.secondary.opacity(0.12) : Color.accentColor.opacity(0.15),
                        in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// − cantidad + (tocar el número permite escribirla).
struct ControlCantidad: View {
    let valor: Double
    let unidad: String
    let alCambiar: (Double) -> Void
    @State private var escribiendo = false
    @State private var texto = ""

    private var paso: Double { valor >= 1 ? 1 : 0.25 }

    var body: some View {
        HStack(spacing: 2) {
            Button { alCambiar(valor - paso) } label: { Image(systemName: "minus.circle").foregroundStyle(ColorIcono.borrar) }
                .disabled(valor - paso <= 0)
            Button {
                texto = cantidad(valor)
                escribiendo = true
            } label: {
                Text(cantidadConUnidad(valor, unidad)).font(.subheadline.weight(.semibold)).frame(minWidth: 44)
            }
            Button { alCambiar(valor + paso) } label: { Image(systemName: "plus.circle").foregroundStyle(ColorIcono.agregar) }
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $escribiendo) {
            HojaTexto(titulo: "Cantidad", etiqueta: unidad.isEmpty ? "Cantidad" : "Cantidad (\(unidad))",
                      teclado: .decimalPad, texto: $texto) { t in
                if let v = leerNumero(t), v > 0 { alCambiar(v) }
            }
        }
    }
}

/// Campo numérico con rótulo visible («Cantidad», «Precio»): se graba al salir del campo o con «Listo».
struct CampoNumero: View {
    let etiqueta: String
    var prefijo: String? = nil
    var sufijo: String? = nil
    let valor: Double?
    var decimales = true
    var permitirVacio = true
    let alCambiar: (Double?) -> Void

    @State private var texto = ""
    @FocusState private var enfocado: Bool

    private func mostrar(_ v: Double?) -> String {
        guard let v else { return "" }
        return decimales ? String(format: "%.2f", v) : cantidad(v)
    }

    private func grabar() {
        let t = texto.trimmingCharacters(in: .whitespaces)
        let v = leerNumero(t)
        if (!t.isEmpty && v == nil) || (t.isEmpty && !permitirVacio) {
            texto = mostrar(valor)
            return
        }
        if v != valor { alCambiar(v) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(etiqueta).font(.caption2).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                if let prefijo { Text(prefijo).font(.callout).foregroundStyle(.secondary) }
                TextField(etiqueta, text: $texto)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .focused($enfocado)
                if let sufijo, !sufijo.isEmpty { Text(sufijo).font(.callout).foregroundStyle(.secondary) }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(enfocado ? Color.accentColor : Color.secondary.opacity(0.4)))
        // Tocar cualquier parte del recuadro (también el rótulo) abre el teclado.
        .contentShape(Rectangle())
        .onTapGesture { enfocado = true }
        .onAppear { texto = mostrar(valor) }
        .onChange(of: valor) { _, nuevo in if !enfocado { texto = mostrar(nuevo) } }
        .onChange(of: enfocado) { _, ahora in if !ahora { grabar() } }
    }
}

/// Botón «Listo» sobre el teclado numérico (que no tiene Enter).
struct TecladoListo: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Listo") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }
}

extension View {
    func tecladoListo() -> some View { modifier(TecladoListo()) }
}

/// Botón «Guardar»: ícono azul de guardar (imagen «Guardar» del catálogo; gemela de IconoGuardar en Flutter).
struct BotonGuardar: View {
    var titulo = "Guardar"
    let accion: () -> Void
    var body: some View {
        Button(action: accion) {
            Label {
                Text(titulo)
            } icon: {
                Image("Guardar").resizable().frame(width: 20, height: 20)
            }
        }
        .tint(.blue)
    }
}

/// Ícono de tienda: local con toldo de colores y carrito (imagen «Tienda» del catálogo; gemela de IconoTienda en
/// Flutter). Se usa en todo lo que es tienda: Maestros → Tiendas, pasar a otra tienda, etc.
struct IconoTienda: View {
    var tamano: CGFloat = 22
    var body: some View {
        Image("Tienda").renderingMode(.original).resizable().interpolation(.high).frame(width: tamano, height: tamano)
    }
}

/// Botón «Cancelar»: «X» gruesa roja.
struct BotonCancelar: View {
    let accion: () -> Void
    var body: some View {
        Button(action: accion) {
            Label {
                Text("Cancelar")
            } icon: {
                Image(systemName: "xmark").fontWeight(.black).foregroundStyle(.red)
            }
        }
        .tint(.red)
    }
}

/// Botón chico para pasar un renglón a otra tienda (el nombre de la tienda ya está en el encabezado del grupo).
struct BotonMoverTienda: View {
    let tiendas: [Tienda]
    let tiendaId: Int?
    let alCambiar: (Int?) -> Void

    var body: some View {
        Menu {
            Button { alCambiar(nil) } label: {
                if tiendaId == nil { Label("Sin tienda", systemImage: "checkmark") } else { Text("Sin tienda") }
            }
            ForEach(tiendas) { t in
                Button { alCambiar(t.id) } label: {
                    if tiendaId == t.id { Label(t.nombre, systemImage: "checkmark") } else { Text(t.nombre) }
                }
            }
        } label: {
            IconoTienda(tamano: 24)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Pasar a otra tienda")
    }
}

/// Hoja chica para escribir un texto, con Cancelar (X roja) y Guardar (ícono azul de guardar).
struct HojaTexto: View {
    let titulo: String
    var etiqueta = "Nombre"
    var teclado: UIKeyboardType = .default
    @Binding var texto: String
    let alGuardar: (String) -> Void

    @Environment(\.dismiss) private var cerrar
    @FocusState private var enfocado: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField(etiqueta, text: $texto)
                    .keyboardType(teclado)
                    .focused($enfocado)
                    .onSubmit(guardar)
            }
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) { BotonGuardar { guardar() } }
            }
        }
        .presentationDetents([.height(190)])
        .onAppear { enfocado = true }
    }

    private func guardar() {
        alGuardar(texto)
        cerrar()
    }
}

/// Pide un texto en una hoja chica (nuevo plan, renombrar, nueva categoría, descripción…).
struct PedirTexto: ViewModifier {
    let titulo: String
    @Binding var presente: Bool
    @Binding var texto: String
    var etiqueta = "Nombre"
    let alGuardar: (String) -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $presente) {
            HojaTexto(titulo: titulo, etiqueta: etiqueta, texto: $texto, alGuardar: alGuardar)
        }
    }
}

extension View {
    func pedirTexto(_ titulo: String, presente: Binding<Bool>, texto: Binding<String>, etiqueta: String = "Nombre",
                    alGuardar: @escaping (String) -> Void) -> some View {
        modifier(PedirTexto(titulo: titulo, presente: presente, texto: texto, etiqueta: etiqueta, alGuardar: alGuardar))
    }
}

/// Título de sección como en Flutter (mayúsculas, color de acento).
struct TituloSeccion: View {
    let texto: String
    var body: some View { Text(texto.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor) }
}

/// El ícono de la app (carrito de compras) para mostrar dentro de la app. Igual que LogoZer en Flutter.
struct LogoZer: View {
    var lado: CGFloat = 88
    var conNombre = true

    var body: some View {
        VStack(spacing: 4) {
            Image("Logo")
                .resizable()
                .frame(width: lado, height: lado)
                .clipShape(RoundedRectangle(cornerRadius: lado * 0.22, style: .continuous))
            if conNombre {
                Text("ZerShopping").font(.title2.weight(.semibold)).padding(.top, 6)
                Text("v\(Version.numero)").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Ícono de color del equipo donde se ingresó un dato: computadora azul, celular verde, tablet naranja.
/// Los datos que vienen con la app (sin origen) no llevan ícono. Igual que IconoOrigen en Flutter.
/// Botón «＋» para agregar algo: solo el ícono (el texto queda para VoiceOver).
struct BotonMas: View {
    let descripcion: String
    let accion: () -> Void
    var body: some View {
        Button(action: accion) { Image(systemName: "plus").foregroundStyle(ColorIcono.agregar) }.accessibilityLabel(descripcion)
    }
}

/// Botón «ojo» para desplegar o replegar todos los grupos de una lista. Ojo abierto: todo (o algo) está
/// replegado y al tocarlo se despliega todo. Ojo cerrado: todo está desplegado y al tocarlo se repliega todo.
struct BotonOjo: View {
    let todoAbierto: Bool
    let alTocar: () -> Void
    var body: some View {
        Button(action: alTocar) { Image(systemName: todoAbierto ? "eye.slash" : "eye").foregroundStyle(ColorIcono.ver) }
            .accessibilityLabel(todoAbierto ? "Replegar todo" : "Desplegar todo")
    }
}

/// Despliega o repliega todos los grupos: si ya están todos abiertos, los cierra; si no, los abre todos.
func alternarTodos<K: Hashable>(_ abiertos: inout Set<K>, _ todos: [K]) {
    if !todos.isEmpty && todos.allSatisfy(abiertos.contains) {
        abiertos.removeAll()
    } else {
        abiertos.formUnion(todos)
    }
}

/// Título de la barra superior de cada pestaña: «ZerShopping - v<versión>».
let tituloApp = "ZerShopping - v\(Version.numero)"

/// El título, chico y pegado a la izquierda de la barra (en lugar del título centrado de iOS).
/// Tocarlo abre «Acerca de» (título, autor, versión y lenguaje); tocar la ventana la cierra.
struct TituloBarra: View {
    @State private var acercaDe = false
    @Environment(\.horizontalSizeClass) private var clase

    var body: some View {
        Button { acercaDe.toggle() } label: {
            HStack(spacing: 6) {
                Image("Logo").resizable().frame(width: 22, height: 22).clipShape(RoundedRectangle(cornerRadius: 5))
                if clase == .compact {
                    // iPhone: en dos líneas, para que la versión no se corte en la barra angosta.
                    VStack(alignment: .leading, spacing: 0) {
                        Text("ZerShopping").font(.subheadline.weight(.semibold))
                        Text("v\(Version.numero)").font(.caption2).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    .fixedSize()
                } else {
                    Text(tituloApp).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Acerca de ZerShopping")
        .popover(isPresented: $acercaDe) {
            AcercaDe()
                .onTapGesture { acercaDe = false }
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// Ventana «Acerca de» (gemela de mostrarAcercaDe en lib/pantallas/logo.dart).
struct AcercaDe: View {
    var body: some View {
        VStack(spacing: 6) {
            Image("Logo").resizable().frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 14))
            Text("ZerShopping").font(.title3.weight(.bold)).padding(.top, 4)
            Text("Asistente de compras del supermercado").font(.caption).foregroundStyle(.secondary)
            VStack(spacing: 4) {
                fila("Autor", "Sergio Carranza")
                fila("Versión", Version.numero)
                fila("Lenguaje", "Swift (SwiftUI)")
            }
            .padding(.top, 8)
            Text("Tocá para cerrar").font(.caption2).foregroundStyle(.secondary).padding(.top, 8)
        }
        .padding(20)
        .frame(width: 280)
        .contentShape(Rectangle())
    }

    private func fila(_ etiqueta: String, _ valor: String) -> some View {
        HStack {
            Text(etiqueta).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
            Text(valor)
            Spacer()
        }
        .font(.callout)
    }
}

/// Productos de una tienda (id 0 = «Sin tienda»).
struct GrupoTienda: Identifiable {
    let id: Int
    let nombre: String
    let items: [Item]
}

/// Agrupa renglones por tienda: tiendas en orden alfabético y «Sin tienda» al final.
func agruparPorTienda(_ items: [Item]) -> [GrupoTienda] {
    var porTienda: [Int: [Item]] = [:]
    var nombres: [Int: String] = [:]
    for it in items {
        let k = it.tiendaId ?? 0
        porTienda[k, default: []].append(it)
        nombres[k] = it.tiendaId == nil ? "Sin tienda" : (it.tienda ?? "Tienda")
    }
    let orden = porTienda.keys.sorted { a, b in
        if a == 0 || b == 0 { return b == 0 && a != 0 }
        return compararTexto(nombres[a]!, nombres[b]!) < 0
    }
    return orden.map { GrupoTienda(id: $0, nombre: nombres[$0]!, items: porTienda[$0]!) }
}

/// Encabezado de un grupo que se abre y se cierra con un toque (categorías, tiendas).
struct EncabezadoPlegable: View {
    let titulo: String
    let abierto: Bool
    /// Texto a la derecha (por ejemplo «2 de 5»).
    var detalle: String? = nil
    /// Muestra una marca de «completo».
    var completo = false
    let alTocar: () -> Void
    /// «＋» propio del grupo: agrega un elemento en ese grupo (no abre ni cierra el grupo).
    var alAgregar: (() -> Void)? = nil
    var descripcionAgregar = "Agregar"
    /// Título como enlace (azul y subrayado).
    var enlace = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: alTocar) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .rotationEffect(.degrees(abierto ? 90 : 0))
                    // El título y, a su lado, la cantidad (así el «＋» de la derecha queda solo y fácil de tocar).
                    Text(titulo).font(.subheadline.weight(.semibold))
                        .foregroundStyle(enlace ? Color(red: 0.12, green: 0.53, blue: 0.90) : Color.accentColor)
                        .underline(enlace)
                    if let detalle { Text(detalle).font(.caption).foregroundStyle(.secondary).padding(.leading, 4) }
                    Spacer()
                    if completo { Image(systemName: "checkmark.circle.fill").foregroundStyle(ColorIcono.agregar) }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if let alAgregar {
                Button(action: alAgregar) { Image(systemName: "plus.circle").imageScale(.large).foregroundStyle(ColorIcono.agregar) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(descripcionAgregar)
            }
        }
        .foregroundStyle(Color.accentColor)
        .textCase(nil)
        .animation(.easeInOut(duration: 0.15), value: abierto)
    }
}

/// Descripción de un renglón (marca, tamaño…). Con alTocar se puede editar; vacía muestra «Agregar descripción».
struct TextoDescripcion: View {
    let texto: String
    var alTocar: (() -> Void)? = nil

    var body: some View {
        if texto.isEmpty && alTocar == nil {
            EmptyView()
        } else if let alTocar {
            Button(action: alTocar) { etiqueta }.buttonStyle(.borderless)
        } else {
            etiqueta
        }
    }

    private var etiqueta: some View {
        let vacia = texto.isEmpty
        return Label(vacia ? "Agregar descripción" : texto, systemImage: vacia ? "plus" : "text.alignleft")
            .font(.caption)
            .italic(!vacia)
            .foregroundStyle(vacia ? Color.accentColor : Color.secondary)
            .lineLimit(2)
    }
}

/// Nombre del equipo donde se ingresó un dato («la Mac», «el iPhone»…); «» si vino con la app.
func nombreDeEquipo(_ origen: String) -> String {
    switch origen {
    case "mac": return "la Mac"
    case "iphone": return "el iPhone"
    case "ipad": return "el iPad"
    case "android": return "el celular Android"
    case "android-tablet": return "la tablet Android"
    case "web": return "la web"
    default: return origen
    }
}

/// «3 producto(s) · ingresado en el iPhone» (sin el equipo si el dato vino con la app).
func detalleConEquipo(_ detalle: String, _ origen: String) -> String {
    origen.isEmpty ? detalle : "\(detalle) · ingresado en \(nombreDeEquipo(origen))"
}

struct IconoOrigen: View {
    let origen: String
    var lado: CGFloat = 14

    private var datos: (String, Color, String)? {
        switch origen {
        case "mac", "web", "windows", "linux": return ("desktopcomputer", Color(red: 0.12, green: 0.53, blue: 0.90), "la Mac")
        case "iphone", "android": return ("iphone", Color(red: 0.26, green: 0.63, blue: 0.28), "el iPhone")
        case "ipad", "android-tablet": return ("ipad", Color(red: 0.98, green: 0.55, blue: 0.0), "el iPad")
        default: return nil
        }
    }

    var body: some View {
        if let d = datos {
            Image(systemName: d.0)
                .font(.system(size: lado))
                .foregroundStyle(d.1)
                .accessibilityLabel("Ingresado en \(d.2)")
        }
    }
}

/// Botón ↻ de la barra de arriba: sincroniza con la Mac (sin dirección guardada, abre la pantalla Sincronizar).
struct BotonSincronizar: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var configurar = false

    var body: some View {
        Button {
            if conexion.direccionMac == nil {
                configurar = true
                return
            }
            Task {
                do {
                    avisos.mostrar(textoResultado(try await conexion.sincronizar()))
                } catch {
                    avisos.mostrar(error.localizedDescription)
                }
            }
        } label: {
            if conexion.sincronizando { ProgressView() } else { Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(ColorIcono.sincronizar) }
        }
        .disabled(conexion.sincronizando)
        .accessibilityLabel("Sincronizar con la Mac")
        .sheet(isPresented: $configurar) { NavigationStack { ServidorVista() } }
    }
}

/// v1.25.0: número consecutivo de cada renglón (1, 2, 3…) en el orden en que se muestran: por tienda, como
/// agruparPorTienda, y dentro de cada tienda en su orden. Cuenta también las tiendas replegadas.
func numerarPorTienda(_ items: [Item]) -> [Int: Int] {
    var n: [Int: Int] = [:]
    var k = 0
    for g in agruparPorTienda(items) {
        for it in g.items {
            k += 1
            n[it.id] = k
        }
    }
    return n
}

/// El número del renglón, a la izquierda del producto («3.»). Gemelo: NumeroFila en comunes.dart.
struct NumeroFila: View {
    let numero: Int?
    var body: some View {
        Text(numero.map { "\($0)." } ?? "")
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(.secondary)
            .frame(minWidth: 24, alignment: .trailing)
    }
}

/// v1.26.0: ícono de archivar (tres carpetas archivadoras; imagen «Archivar» del catálogo). Gemelo: IconoArchivar en Flutter.
struct IconoArchivar: View {
    var tamano: CGFloat = 24
    var body: some View {
        Image("Archivar").renderingMode(.original).resizable().interpolation(.high).frame(width: tamano, height: tamano)
    }
}

/// v1.27.0: los productos de un plan o de una compra, agrupados por tienda y numerados 1, 2, 3…, para mostrarlos
/// desplegados debajo de su fila (Planear e Historial). Con [simbolo]: precios y subtotal de cada tienda.
/// Gemelo: ProductosPorTienda en comunes.dart.
struct ProductosPorTienda: View {
    let items: [Item]
    var simbolo: String? = nil
    /// v1.30.0: se ven solo las tiendas; los productos de cada una aparecen al tocarla.
    @State private var abiertas: Set<Int> = []

    var body: some View {
        let numeros = numerarPorTienda(items)
        VStack(alignment: .leading, spacing: 2) {
            ForEach(agruparPorTienda(items)) { g in
                let abierta = abiertas.contains(g.id)
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(ColorIcono.ver)
                        .rotationEffect(.degrees(abierta ? 90 : 0))
                    IconoTienda(tamano: 18)
                    Text(g.nombre).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(([g.items.count == 1 ? "1 producto" : "\(g.items.count) productos"]
                          + (simbolo.map { [montoConMoneda(g.items.reduce(0) { $0 + ($1.precio ?? 0) }, $0)] } ?? []))
                            .joined(separator: " · "))
                        .font(.caption.weight(.semibold))
                }
                .padding(.top, 8).padding(.bottom, 4)
                .contentShape(Rectangle())
                .highPriorityGesture(TapGesture().onEnded {
                    if abierta { abiertas.remove(g.id) } else { abiertas.insert(g.id) }
                })
                if abierta {
                ForEach(g.items) { it in
                    HStack(spacing: 6) {
                        NumeroFila(numero: numeros[it.id])
                        Text(([it.producto] + (it.descripcion.isEmpty ? [] : [it.descripcion])).joined(separator: " · "))
                            .font(.subheadline)
                        Spacer()
                        Text(cantidadConUnidad(it.cantidad, it.unidad)).font(.caption).foregroundStyle(.secondary)
                        if let simbolo {
                            Text(it.precio.map { montoConMoneda($0, simbolo) } ?? "—")
                                .font(.subheadline).frame(minWidth: 72, alignment: .trailing)
                        }
                    }
                }
            }
            }
        }
    }
}

/// v1.28.0: ícono de pestaña con su propio color (la barra de pestañas de iOS los pinta a todos igual si no se
/// entrega la imagen ya coloreada). [contorno]: borde gris fino, para el blanco de Historial sobre la barra clara.
func iconoPestana(_ simbolo: String, _ color: UIColor, contorno: Bool = false) -> Image {
    let conf = UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
    guard let base = UIImage(systemName: simbolo, withConfiguration: conf) else { return Image(systemName: simbolo) }
    let frente = base.withTintColor(color, renderingMode: .alwaysOriginal)
    guard contorno else { return Image(uiImage: frente) }
    let borde = base.withTintColor(.systemGray, renderingMode: .alwaysOriginal)
    let tam = CGSize(width: base.size.width + 2, height: base.size.height + 2)
    let img = UIGraphicsImageRenderer(size: tam).image { _ in
        for (dx, dy) in [(0.0, 1.0), (2.0, 1.0), (1.0, 0.0), (1.0, 2.0)] { borde.draw(at: CGPoint(x: dx, y: dy)) }
        frente.draw(at: CGPoint(x: 1, y: 1))
    }
    return Image(uiImage: img.withRenderingMode(.alwaysOriginal))
}
