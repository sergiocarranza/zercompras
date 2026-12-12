// Maestros: productos (agrupados por categoría), categorías, tiendas, unidades y monedas, en orden alfabético (como maestros.dart).
// (En el código y en la base las categorías se siguen llamando «tipos».)
import SwiftUI

struct MaestrosVista: View {
    enum Parte: String, CaseIterable, Identifiable {
        case productos = "Productos", tipos = "Categorías", tiendas = "Tiendas", unidades = "Unidades", monedas = "Monedas"
        var id: String { rawValue }
        var icono: String {
            switch self {
            case .productos: "basket"
            case .tipos: "square.grid.2x2"
            case .tiendas: "storefront"
            case .unidades: "ruler"
            case .monedas: "banknote"
            }
        }
        var color: Color {
            switch self {
            case .productos: ColorIcono.producto
            case .tipos: ColorIcono.categoria
            case .tiendas: ColorIcono.tienda
            case .unidades: ColorIcono.unidad
            case .monedas: ColorIcono.moneda
            }
        }
    }

    @EnvironmentObject var conexion: Conexion
    @State private var parte: Parte = .productos
    @State private var servidor = false
    /// Cada toque en «＋» suma uno: la lista que se está viendo abre su alta.
    @State private var altas = 0
    /// Categorías abiertas en Productos y todas las que hay (para el ojo).
    @State private var abiertas: Set<String> = []
    @State private var categorias: [String] = []
    /// Con el ojo, en las listas simples: replegado muestra solo los nombres; desplegado, el detalle de cada fila.
    @State private var detalles = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // En la misma fila: a la izquierda el ojo (desplegar o replegar todo; en las listas simples, mostrar u
                // ocultar el detalle) y, a la derecha, «＋» para agregar en la lista que se ve.
                HStack(spacing: 8) {
                    if parte == .productos {
                        BotonOjo(todoAbierto: !categorias.isEmpty && categorias.allSatisfy(abiertas.contains)) {
                            alternarTodos(&abiertas, categorias)
                        }
                        .imageScale(.large)
                    } else {
                        BotonOjo(todoAbierto: detalles) { detalles.toggle() }
                            .imageScale(.large)
                    }
                    // Pestañas con desplazamiento lateral (como el TabBar de Flutter), con flechas si hay más a los lados.
                    PestanasMaestros(parte: $parte)
                    Button { altas += 1 } label: { Image(systemName: "plus.circle").imageScale(.large).foregroundStyle(ColorIcono.agregar) }
                        .accessibilityLabel("Agregar")
                }
                .padding(.horizontal).padding(.bottom, 8)
                switch parte {
                case .productos: ProductosLista(alta: altas, abiertas: $abiertas, categorias: $categorias)
                case .tipos: NombresLista(singular: "categoría", nuevo: "Nueva", icono: "square.grid.2x2",
                                          aviso: "Solo se puede si no tiene productos.", deTipos: true, alta: altas,
                                          detalles: detalles)
                case .tiendas: NombresLista(singular: "tienda", nuevo: "Nueva", icono: "storefront",
                                            aviso: "Los planes y compras que la usaban quedan sin tienda.", deTipos: false,
                                            alta: altas, detalles: detalles)
                case .unidades: UnidadesLista(alta: altas, detalles: detalles)
                case .monedas: MonedasLista(alta: altas, detalles: detalles)
                }
            }
            .navigationTitle(tituloApp)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TituloBarra() }
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } // sin título centrado
                ToolbarItemGroup(placement: .topBarLeading) {
                    BotonSincronizar()
                    Button { servidor = true } label: { Image(systemName: "gearshape").foregroundStyle(ColorIcono.info) }
                        .accessibilityLabel("Sincronización con la Mac")
                }
            }
            .sheet(isPresented: $servidor) { NavigationStack { ServidorVista() } }
        }
    }
}

/// Fila de pestañas de Maestros: se desplaza de costado y muestra una flechita a la izquierda o a la derecha cuando
/// hay más pestañas hacia ese lado (gemelo de DesplazableConFlechas en comunes.dart). Se mide dónde quedan la
/// primera y la última pestaña respecto del borde visible de la fila.
struct PestanasMaestros: View {
    @Binding var parte: MaestrosVista.Parte
    @State private var marcos: [MaestrosVista.Parte: CGRect] = [:]

    private struct Marcos: PreferenceKey {
        static var defaultValue: [MaestrosVista.Parte: CGRect] = [:]
        static func reduce(value: inout [MaestrosVista.Parte: CGRect], nextValue: () -> [MaestrosVista.Parte: CGRect]) {
            value.merge(nextValue()) { _, nuevo in nuevo }
        }
    }

    var body: some View {
        GeometryReader { fila in
            let visible = fila.frame(in: .global)
            let todas = MaestrosVista.Parte.allCases
            let hayIzquierda = (marcos[todas.first!]?.minX ?? visible.minX) < visible.minX - 1
            let hayDerecha = (marcos[todas.last!]?.maxX ?? visible.maxX) > visible.maxX + 1
            ScrollViewReader { lector in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(todas) { p in
                            Button {
                                parte = p
                                withAnimation { lector.scrollTo(p, anchor: .center) }
                            } label: {
                                VStack(spacing: 2) {
                                    if p == .tiendas { IconoTienda(tamano: 22) } else { Image(systemName: p.icono).foregroundStyle(p.color) }
                                    Text(p.rawValue)
                                        .font(.caption.weight(parte == p ? .semibold : .regular))
                                        .foregroundStyle(parte == p ? Color.accentColor : Color.primary)
                                        .fixedSize()
                                }
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .overlay(alignment: .bottom) {
                                    if parte == p { Capsule().fill(Color.accentColor).frame(height: 2) }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(p)
                            .background(GeometryReader { g in
                                Color.clear.preference(key: Marcos.self, value: [p: g.frame(in: .global)])
                            })
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .onPreferenceChange(Marcos.self) { m in marcos = m }
                .onAppear { lector.scrollTo(parte, anchor: .center) }
            }
            .overlay(alignment: .leading) { if hayIzquierda { flecha("chevron.left", desde: .leading) } }
            .overlay(alignment: .trailing) { if hayDerecha { flecha("chevron.right", desde: .trailing) } }
        }
        .frame(height: 46)
    }

    private func flecha(_ simbolo: String, desde: UnitPoint) -> some View {
        Image(systemName: simbolo)
            .font(.caption.weight(.bold))
            .foregroundStyle(ColorIcono.ver)
            .frame(width: 18)
            .frame(maxHeight: .infinity)
            .background(LinearGradient(colors: [Color(.systemBackground), Color(.systemBackground).opacity(0)],
                                       startPoint: desde, endPoint: desde == .leading ? .trailing : .leading))
            .allowsHitTesting(false)
    }
}

// ------------------------------------------------------------------ productos

struct ProductosLista: View {
    /// Cambia cuando se toca «＋» en la fila de pestañas.
    let alta: Int
    /// Categorías abiertas (empiezan plegadas; abrir una cierra la que estaba abierta) y todas las que hay.
    @Binding var abiertas: Set<String>
    @Binding var categorias: [String]
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var productos: [Producto]?
    @State private var editando: Producto?
    @State private var nuevo = false
    /// «＋» de una categoría: alta de un producto ya en esa categoría.
    @State private var nuevoEnTipo: Int?
    @State private var aEliminar: Producto?

    private func cargar() async {
        await avisos.intentar { productos = try await conexion.repo.productos() }
        categorias = agruparPorTipo(productos ?? []).map(\.id)
    }

    /// Un toque abre la categoría (y cierra la que estaba abierta); otro toque la cierra.
    private func alternar(_ categoria: String) {
        if abiertas.contains(categoria) {
            abiertas.remove(categoria)
        } else {
            abiertas = [categoria]
        }
    }

    var body: some View {
        Group {
            if let productos {
                List {
                    ForEach(agruparPorTipo(productos)) { g in
                        Section {
                            if abiertas.contains(g.id) {
                            ForEach(g.productos) { p in
                                Button { editando = p } label: {
                                    HStack {
                                        Text(p.nombre).foregroundStyle(.primary)
                                        IconoOrigen(origen: p.origen)
                                        Spacer()
                                        if !p.unidad.isEmpty { Text(p.unidad).font(.caption).foregroundStyle(.secondary) }
                                    }
                                }
                                .swipeActions {
                                    Button(role: .destructive) { aEliminar = p } label: { Label("Eliminar", systemImage: "trash") }
                                }
                            }
                            }
                        } header: {
                            EncabezadoPlegable(titulo: g.id, abierto: abiertas.contains(g.id),
                                               detalle: "(\(g.productos.count))",
                                               alTocar: { alternar(g.id) },
                                               alAgregar: {
                                                   nuevoEnTipo = g.productos.first?.tipoId
                                                   abiertas = [g.id]
                                               },
                                               descripcionAgregar: "Nuevo producto en \(g.id)",
                                               enlace: true)
                        }
                    }
                }
                .overlay { if productos.isEmpty { Vacio(icono: "basket", texto: "No hay productos.") } }
                .refreshable { await cargar() }
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .onChange(of: alta) { _, _ in nuevo = true }
        .task { await cargar() }
        .sheet(item: $editando) { p in EditarProducto(producto: p) { _ in Task { await cargar() } } }
        .sheet(isPresented: $nuevo) { EditarProducto(producto: nil) { _ in Task { await cargar() } } }
        .sheet(isPresented: Binding(get: { nuevoEnTipo != nil }, set: { if !$0 { nuevoEnTipo = nil } })) {
            EditarProducto(producto: nil, tipoInicial: nuevoEnTipo) { _ in Task { await cargar() } }
        }
        .confirmationDialog("¿Eliminar «\(aEliminar?.nombre ?? "")»? También se quita de los planes. Las compras ya registradas lo conservan.",
                            isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar producto", role: .destructive) {
                guard let p = aEliminar else { return }
                Task {
                    await avisos.intentar { try await conexion.repo.eliminarProducto(id: p.id) }
                    await cargar()
                }
            }
        }
    }
}

/// Alta o edición de un producto. [alGuardar] recibe el id guardado.
struct EditarProducto: View {
    let producto: Producto?
    var nombreInicial = ""
    /// Categoría ya elegida al dar de alta (el «＋» de cada categoría).
    var tipoInicial: Int? = nil
    let alGuardar: (Int) -> Void

    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    /// Unidad elegida (id en el maestro; 0 = sin unidad). Se guarda su abreviatura.
    @State private var unidadId = 0
    @State private var unidades: [Unidad] = []
    @State private var nuevaUnidad = false
    @State private var tipoId = 0
    @State private var tipos: [Tipo] = []
    @State private var error: String?
    @State private var pidiendoTipo = false
    @State private var nombreTipo = ""
    @State private var cargado = false

    var body: some View {
        NavigationStack {
            Form {
                // La categoría va primero; en la lista se busca escribiendo su primera letra.
                HStack {
                    NavigationLink {
                        ElegirOpcion(titulo: "Categoría", opciones: tipos.map { OpcionLista(id: $0.id, nombre: $0.nombre) }, seleccion: $tipoId)
                    } label: {
                        LabeledContent("Categoría", value: tipos.first { $0.id == tipoId }?.nombre ?? "")
                    }
                    BotonMas(descripcion: "Nueva categoría") { nombreTipo = ""; pidiendoTipo = true }
                        .buttonStyle(.borderless)
                }
                TextField("Nombre", text: $nombre).textInputAutocapitalization(.sentences)
                HStack {
                NavigationLink {
                    ElegirOpcion(titulo: "Unidad",
                                 opciones: [OpcionLista(id: 0, nombre: "Sin unidad")]
                                     + unidades.map { OpcionLista(id: $0.id, nombre: "\($0.nombre) (\($0.abreviatura))") },
                                 seleccion: $unidadId)
                } label: {
                    LabeledContent("Unidad", value: unidades.first { $0.id == unidadId }.map { "\($0.nombre) (\($0.abreviatura))" }
                                   ?? "Sin unidad")
                }
                BotonMas(descripcion: "Nueva unidad") { nuevaUnidad = true }
                    .buttonStyle(.borderless)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(producto == nil ? "Nuevo producto" : "Editar producto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) { BotonGuardar { Task { await guardar() } } }
            }
            .task {
                // Solo la primera vez (al volver de elegir la categoría la vista reaparece).
                if cargado { return }
                cargado = true
                nombre = producto?.nombre ?? nombreInicial.trimmingCharacters(in: .whitespaces)
                await avisos.intentar {
                    tipos = try await conexion.repo.tipos()
                    unidades = try await conexion.repo.unidades()
                }
                let actual = (producto?.unidad ?? "").lowercased()
                unidadId = unidades.first { $0.abreviatura.lowercased() == actual }?.id ?? 0
                tipoId = producto?.tipoId ?? tipos.first(where: { $0.id == tipoInicial })?.id ?? tipos.first?.id ?? 0
            }
            .sheet(isPresented: $nuevaUnidad) {
                EditarUnidad(unidad: nil) { abreviatura in
                    Task {
                        await avisos.intentar { unidades = try await conexion.repo.unidades() }
                        unidadId = unidades.first { $0.abreviatura == abreviatura }?.id ?? unidadId
                    }
                }
            }
            .pedirTexto("Nueva categoría", presente: $pidiendoTipo, texto: $nombreTipo) { n in
                Task {
                    do {
                        let id = try await conexion.repo.crearTipo(nombre: n)
                        tipos = try await conexion.repo.tipos()
                        tipoId = id
                    } catch { self.error = "\(error.localizedDescription)" }
                }
            }
        }
    }

    private func guardar() async {
        if tipos.isEmpty { error = "Primero creá una categoría (Maestros › Categorías)."; return }
        let unidad = unidades.first { $0.id == unidadId }?.abreviatura ?? ""
        do {
            let id: Int
            if let p = producto {
                try await conexion.repo.editarProducto(id: p.id, nombre: nombre, tipoId: tipoId, unidad: unidad)
                id = p.id
            } else {
                id = try await conexion.repo.crearProducto(nombre: nombre, tipoId: tipoId, unidad: unidad)
            }
            alGuardar(id)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// ------------------------------------------------------------------ tipos y tiendas

/// Lista simple de nombres con alta, renombrar y eliminar (tipos o tiendas).
struct NombresLista: View {
    let singular: String
    let nuevo: String // «Nuevo tipo» / «Nueva tienda»
    let icono: String
    let aviso: String
    let deTipos: Bool
    /// Cambia cuando se toca «＋» en la fila de pestañas.
    let alta: Int
    /// Ojo: mostrar el detalle de cada fila.
    let detalles: Bool

    struct Fila: Identifiable { let id: Int; let nombre: String; let origen: String; var detalle = "" }

    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var filas: [Fila]?
    @State private var pidiendo = false
    @State private var texto = ""
    @State private var renombrando: Fila?
    @State private var aEliminar: Fila?
    /// «＋» de una categoría: producto nuevo en esa categoría.
    @State private var nuevoEnTipo: Int?

    private var repo: Almacen { conexion.repo }

    private func cargar() async {
        await avisos.intentar {
            if deTipos {
                let productos = try await repo.productos()
                filas = try await repo.tipos().map { t in
                    Fila(id: t.id, nombre: t.nombre, origen: t.origen,
                         detalle: "(\(productos.filter { $0.tipoId == t.id }.count))")
                }
            } else {
                // Contador: cuántos productos de los planes abiertos faltan comprar en esa tienda. El plan que se
                // está comprando cuenta por su compra abierta (sin lo ya comprado y con la tienda que tenga ahí).
                var porTienda: [Int: Int] = [:]
                let abierta = try await repo.compraAbierta()
                for p in try await repo.planesActivos() {
                    if let c = abierta, c.planId == p.id {
                        for it in try await repo.itemsCompra(compraId: c.id) where it.planeado && !it.comprado {
                            if let t = it.tiendaId { porTienda[t, default: 0] += 1 }
                        }
                    } else {
                        for it in try await repo.itemsPlan(planId: p.id) {
                            if let t = it.tiendaId { porTienda[t, default: 0] += 1 }
                        }
                    }
                }
                filas = try await repo.tiendas().map { t in
                    Fila(id: t.id, nombre: t.nombre, origen: t.origen,
                         detalle: "(\(porTienda[t.id] ?? 0))")
                }
            }
        }
    }

    private func hacer(_ f: @escaping () async throws -> Void) {
        Task {
            await avisos.intentar(f)
            await cargar()
        }
    }

    var body: some View {
        Group {
            if let filas {
                List(filas) { f in
                    // Nombre a la izquierda, la cantidad al medio y (en categorías) el «＋» a la derecha.
                    HStack(spacing: 8) {
                        Button { texto = f.nombre; renombrando = f } label: {
                            HStack(spacing: 6) {
                                if detalles { if icono == "storefront" { IconoTienda(tamano: 20) } else { Image(systemName: icono).foregroundStyle(ColorIcono.categoria) } }
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(f.nombre).foregroundStyle(.primary)
                                        if detalles { IconoOrigen(origen: f.origen) }
                                    }
                                    if detalles && !f.origen.isEmpty {
                                        Text("Ingresado en \(nombreDeEquipo(f.origen))").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        Text(f.detalle).font(.caption).foregroundStyle(.secondary).frame(width: 110)
                        if deTipos {
                            Button { nuevoEnTipo = f.id } label: { Image(systemName: "plus.circle").imageScale(.large).foregroundStyle(ColorIcono.agregar) }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Nuevo producto en \(f.nombre)")
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 12))
                    .swipeActions {
                        Button(role: .destructive) { aEliminar = f } label: { Label("Eliminar", systemImage: "trash") }
                    }
                }
                .environment(\.defaultMinListRowHeight, 32)
                .overlay { if filas.isEmpty { Vacio(icono: icono, texto: "No hay registros.") } }
                .refreshable { await cargar() }
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .onChange(of: alta) { _, _ in
            texto = ""
            pidiendo = true
        }
        .sheet(isPresented: Binding(get: { nuevoEnTipo != nil }, set: { if !$0 { nuevoEnTipo = nil } })) {
            EditarProducto(producto: nil, tipoInicial: nuevoEnTipo) { _ in Task { await cargar() } }
        }
        .task { await cargar() }
        .pedirTexto("\(nuevo) \(singular)", presente: $pidiendo, texto: $texto) { n in
            hacer {
                if deTipos { _ = try await repo.crearTipo(nombre: n) } else { _ = try await repo.crearTienda(nombre: n) }
            }
        }
        .pedirTexto("Renombrar \(singular)", presente: Binding(get: { renombrando != nil },
                                                               set: { if !$0 { renombrando = nil } }),
                    texto: $texto) { n in
            guard let f = renombrando else { return }
            hacer {
                if deTipos { try await repo.renombrarTipo(id: f.id, nombre: n) } else { try await repo.renombrarTienda(id: f.id, nombre: n) }
            }
        }
        .confirmationDialog("¿Eliminar «\(aEliminar?.nombre ?? "")»? \(aviso)",
                            isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                guard let f = aEliminar else { return }
                hacer {
                    if deTipos { try await repo.eliminarTipo(id: f.id) } else { try await repo.eliminarTienda(id: f.id) }
                }
            }
        }
    }
}

// ------------------------------------------------------------------ unidades

struct UnidadesLista: View {
    /// Cambia cuando se toca «＋» en la fila de pestañas.
    let alta: Int
    /// Ojo: mostrar el detalle de cada fila.
    let detalles: Bool
    /// Cuántos productos usan cada abreviatura (en minúsculas).
    @State private var usos: [String: Int] = [:]
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var unidades: [Unidad]?
    @State private var editando: Unidad?
    @State private var nueva = false
    @State private var aEliminar: Unidad?

    private func cargar() async {
        await avisos.intentar {
            unidades = try await conexion.repo.unidades()
            var u: [String: Int] = [:]
            for p in try await conexion.repo.productos() { u[p.unidad.lowercased(), default: 0] += 1 }
            usos = u
        }
    }

    var body: some View {
        Group {
            if let unidades {
                List(unidades) { u in
                    Button { editando = u } label: {
                        // Nombre a la izquierda y cuántos productos la usan al medio.
                        HStack(spacing: 8) {
                            if detalles {
                                Text(u.abreviatura).font(.caption2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
                                    .frame(width: 28, height: 28)
                                    .background(Color.accentColor.opacity(0.15), in: Circle())
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text(u.nombre).foregroundStyle(.primary)
                                    if detalles { IconoOrigen(origen: u.origen) }
                                }
                                if detalles {
                                    Text(detalleConEquipo("Abreviatura: \(u.abreviatura)", u.origen))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                            Text("(\(usos[u.abreviatura.lowercased()] ?? 0))")
                                .font(.caption).foregroundStyle(.secondary).frame(width: 110)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 12))
                    .swipeActions {
                        Button(role: .destructive) { aEliminar = u } label: { Label("Eliminar", systemImage: "trash") }
                    }
                }
                .environment(\.defaultMinListRowHeight, 32)
                .overlay { if unidades.isEmpty { Vacio(icono: "ruler", texto: "No hay unidades.") } }
                .refreshable { await cargar() }
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .onChange(of: alta) { _, _ in nueva = true }
        .task { await cargar() }
        .sheet(item: $editando) { u in EditarUnidad(unidad: u) { _ in Task { await cargar() } } }
        .sheet(isPresented: $nueva) { EditarUnidad(unidad: nil) { _ in Task { await cargar() } } }
        .confirmationDialog("¿Eliminar \(aEliminar?.nombre ?? "") (\(aEliminar?.abreviatura ?? ""))? Solo se puede si ningún producto la usa.",
                            isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar unidad", role: .destructive) {
                guard let u = aEliminar else { return }
                Task {
                    await avisos.intentar { try await conexion.repo.eliminarUnidad(id: u.id) }
                    await cargar()
                }
            }
        }
    }
}

/// Alta o edición de una unidad. [alGuardar] recibe la abreviatura guardada.
struct EditarUnidad: View {
    let unidad: Unidad?
    let alGuardar: (String) -> Void

    @EnvironmentObject var conexion: Conexion
    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    @State private var abreviatura = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nombre (Kilo, Litro, Docena…)", text: $nombre).textInputAutocapitalization(.sentences)
                TextField("Abreviatura (Kg, L, doc…)", text: $abreviatura).textInputAutocapitalization(.never)
                if unidad != nil {
                    Text("Si cambiás la abreviatura, los productos que la usan pasan a la nueva.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(unidad == nil ? "Nueva unidad" : "Editar unidad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) { BotonGuardar { Task { await guardar() } } }
            }
            .onAppear {
                nombre = unidad?.nombre ?? ""
                abreviatura = unidad?.abreviatura ?? ""
            }
        }
    }

    private func guardar() async {
        do {
            if let u = unidad {
                try await conexion.repo.editarUnidad(id: u.id, nombre: nombre, abreviatura: abreviatura)
            } else {
                _ = try await conexion.repo.crearUnidad(nombre: nombre, abreviatura: abreviatura)
            }
            alGuardar(abreviatura.trimmingCharacters(in: .whitespacesAndNewlines))
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// ------------------------------------------------------------------ monedas

struct MonedasLista: View {
    /// Cambia cuando se toca «＋» en la fila de pestañas.
    let alta: Int
    /// Ojo: mostrar el detalle de cada fila.
    let detalles: Bool
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var monedas: [Moneda]?
    @State private var editando: Moneda?
    @State private var nueva = false
    @State private var aEliminar: Moneda?

    private func cargar() async {
        await avisos.intentar { monedas = try await conexion.repo.monedas() }
    }

    private func hacer(_ f: @escaping () async throws -> Void) {
        Task {
            await avisos.intentar(f)
            await cargar()
        }
    }

    var body: some View {
        Group {
            if let monedas {
                List(monedas) { m in
                    HStack {
                        if detalles {
                            Text(m.simbolo).font(.caption2.weight(.bold)).frame(width: 28, height: 28)
                                .background(Color.accentColor.opacity(0.15), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) { Text(m.nombre); IconoOrigen(origen: m.origen) }
                                Text(detalleConEquipo("Código: \(m.codigo) · símbolo \(m.simbolo)"
                                                      + (m.predeterminada ? " · predeterminada" : ""), m.origen))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } else {
                            Text(m.nombre)
                        }
                        Spacer()
                        Button {
                            hacer { try await conexion.repo.marcarPredeterminada(id: m.id) }
                        } label: {
                            Image(systemName: m.predeterminada ? "star.fill" : "star").foregroundStyle(ColorIcono.estrella)
                                .foregroundStyle(m.predeterminada ? Color.yellow : Color.secondary)
                        }
                        .buttonStyle(.borderless)
                        .disabled(m.predeterminada)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { editando = m }
                    .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 12))
                    .swipeActions {
                        Button(role: .destructive) { aEliminar = m } label: { Label("Eliminar", systemImage: "trash") }
                    }
                }
                .environment(\.defaultMinListRowHeight, 32)
                .refreshable { await cargar() }
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .onChange(of: alta) { _, _ in nueva = true }
        .task { await cargar() }
        .sheet(item: $editando) { m in EditarMoneda(moneda: m) { Task { await cargar() } } }
        .sheet(isPresented: $nueva) { EditarMoneda(moneda: nil) { Task { await cargar() } } }
        .confirmationDialog("¿Eliminar \(aEliminar?.nombre ?? "") (\(aEliminar?.codigo ?? ""))?",
                            isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar moneda", role: .destructive) {
                guard let m = aEliminar else { return }
                hacer { try await conexion.repo.eliminarMoneda(id: m.id) }
            }
        }
    }
}

struct EditarMoneda: View {
    let moneda: Moneda?
    let alGuardar: () -> Void

    @EnvironmentObject var conexion: Conexion
    @Environment(\.dismiss) private var cerrar
    @State private var codigo = ""
    @State private var nombre = ""
    @State private var simbolo = ""
    @State private var predeterminada = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nombre (Sol, Dólar…)", text: $nombre)
                TextField("Código (PEN)", text: $codigo).textInputAutocapitalization(.characters)
                TextField("Símbolo (S/)", text: $simbolo).textInputAutocapitalization(.never)
                // La predeterminada no se puede desmarcar: se elige otra en su lugar.
                Toggle("Predeterminada para compras nuevas", isOn: $predeterminada)
                    .disabled(moneda?.predeterminada == true)
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(moneda == nil ? "Nueva moneda" : "Editar moneda")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) { BotonGuardar { Task { await guardar() } } }
            }
            .onAppear {
                codigo = moneda?.codigo ?? ""
                nombre = moneda?.nombre ?? ""
                simbolo = moneda?.simbolo ?? ""
                predeterminada = moneda?.predeterminada ?? false
            }
        }
    }

    private func guardar() async {
        do {
            if let m = moneda {
                try await conexion.repo.editarMoneda(id: m.id, codigo: codigo, nombre: nombre, simbolo: simbolo,
                                                     predeterminada: predeterminada)
            } else {
                _ = try await conexion.repo.crearMoneda(codigo: codigo, nombre: nombre, simbolo: simbolo,
                                                        predeterminada: predeterminada)
            }
            alGuardar()
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct OpcionLista: Identifiable {
    let id: Int
    let nombre: String
}

/// Lista para elegir una opción, con búsqueda: escribiendo la primera letra (o más) se filtra.
/// En el iPhone hace lo que en Flutter hace el desplegable con teclado (MenuConLetras).
struct ElegirOpcion: View {
    let titulo: String
    let opciones: [OpcionLista]
    @Binding var seleccion: Int
    @Environment(\.dismiss) private var volver
    @State private var busqueda = ""

    private var visibles: [OpcionLista] {
        let f = sinAcentos(busqueda)
        if f.isEmpty { return opciones }
        // Primero las que empiezan con lo escrito; después las que lo contienen.
        let empiezan = opciones.filter { sinAcentos($0.nombre).hasPrefix(f) }
        let contienen = opciones.filter { !sinAcentos($0.nombre).hasPrefix(f) && sinAcentos($0.nombre).contains(f) }
        return empiezan + contienen
    }

    var body: some View {
        List(visibles) { o in
            Button {
                seleccion = o.id
                volver()
            } label: {
                HStack {
                    Text(o.nombre).foregroundStyle(.primary)
                    Spacer()
                    if o.id == seleccion { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                }
            }
        }
        .searchable(text: $busqueda, placement: .navigationBarDrawer(displayMode: .always), prompt: "Escribí la primera letra")
        .onSubmit(of: .search) {
            if let primera = visibles.first {
                seleccion = primera.id
                volver()
            }
        }
        .navigationTitle(titulo)
        .navigationBarTitleDisplayMode(.inline)
    }
}
