// «Planear»: planes de compra activos (puede haber varios) y su detalle (como planear.dart).
import SwiftUI

struct PlanearVista: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var planes: [Plan]?
    @State private var pidiendoNombre = false
    @State private var nombre = ""
    @State private var renombrando: Plan?
    @State private var aEliminar: Plan?
    @State private var ruta: [Int] = []
    /// v1.27.0: planes desplegados (tocar la fila) y sus productos ya leídos.
    @State private var abiertos: Set<Int> = []
    @State private var itemsDe: [Int: [Item]] = [:]

    private func alternar(_ p: Plan) {
        if abiertos.contains(p.id) { abiertos.remove(p.id); return }
        Task {
            if itemsDe[p.id] == nil {
                await avisos.intentar { itemsDe[p.id] = try await conexion.repo.itemsPlan(planId: p.id) }
            }
            abiertos.insert(p.id)
        }
    }

    private func cargar() async {
        await avisos.intentar {
            planes = try await conexion.repo.planesActivos()
            var leidos: [Int: [Item]] = [:]
            for id in abiertos { leidos[id] = try await conexion.repo.itemsPlan(planId: id) }
            itemsDe = leidos
        }
    }

    private func nuevo() {
        nombre = "Plan del \(fecha(Date()))"
        pidiendoNombre = true
    }

    var body: some View {
        NavigationStack(path: $ruta) {
            Group {
                if let planes {
                    if planes.isEmpty {
                        Vacio(icono: "square.and.pencil",
                              texto: "No hay planes de compra activos.\nCreá uno y elegí qué hay que comprar.",
                              boton: "Nuevo plan", accion: nuevo)
                    } else {
                        List(planes) { p in
                            // v1.27.0: sin flecha; tocar la fila despliega sus productos (por tienda, numerados).
                            // «Editar plan» (abajo, o deslizando) abre el plan para cambiarlo.
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("\(p.cantidadItems)").font(.headline).frame(width: 34, height: 34)
                                        .background(Color.accentColor.opacity(0.15), in: Circle())
                                    VStack(alignment: .leading) {
                                        HStack(spacing: 6) { Text(p.nombre); IconoOrigen(origen: p.origen) }
                                        Text("Creado: \(fecha(p.creado)) · \(p.cantidadItems) producto(s)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                                if abiertos.contains(p.id), let items = itemsDe[p.id] {
                                    Divider()
                                    if items.isEmpty {
                                        Text("El plan está vacío.").font(.caption).foregroundStyle(.secondary)
                                    } else {
                                        ProductosPorTienda(items: items)
                                    }
                                    Button { ruta.append(p.id) } label: {
                                        Label("Editar plan", systemImage: "square.and.pencil")
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(ColorIcono.planear)
                                    .padding(.top, 6)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { alternar(p) }
                            .swipeActions {
                                Button(role: .destructive) { aEliminar = p } label: { Label("Eliminar", systemImage: "trash") }
                                Button { ruta.append(p.id) } label: { Label("Editar", systemImage: "square.and.pencil") }
                                    .tint(ColorIcono.planear)
                                Button { nombre = p.nombre; renombrando = p } label: { Label("Renombrar", systemImage: "pencil") }
                                    .tint(.orange)
                            }
                        }
                        .refreshable { await cargar() }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(tituloApp)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Int.self) { id in DetallePlan(planId: id) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TituloBarra() }
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } // sin título centrado
                ToolbarItem(placement: .topBarLeading) { BotonSincronizar() }
                ToolbarItem(placement: .primaryAction) {
                    BotonMas(descripcion: "Nuevo plan", accion: nuevo)
                }
            }
            .task { await cargar() }
            .onChange(of: ruta) { _, r in if r.isEmpty { Task { await cargar() } } }
            .pedirTexto("Nuevo plan de compra", presente: $pidiendoNombre, texto: $nombre) { n in
                Task {
                    var id = 0
                    if await avisos.intentar({ id = try await conexion.repo.crearPlan(nombre: n) }) {
                        await cargar()
                        ruta.append(id)
                    }
                }
            }
            .pedirTexto("Renombrar plan", presente: Binding(get: { renombrando != nil },
                                                            set: { if !$0 { renombrando = nil } }),
                        texto: $nombre) { n in
                guard let p = renombrando else { return }
                Task {
                    await avisos.intentar { try await conexion.repo.renombrarPlan(id: p.id, nombre: n) }
                    await cargar()
                }
            }
            .confirmationDialog("¿Eliminar «\(aEliminar?.nombre ?? "")» y sus \(aEliminar?.cantidadItems ?? 0) producto(s)?",
                                isPresented: Binding(get: { aEliminar != nil }, set: { if !$0 { aEliminar = nil } }),
                                titleVisibility: .visible) {
                Button("Eliminar plan", role: .destructive) {
                    guard let p = aEliminar else { return }
                    Task {
                        await avisos.intentar { try await conexion.repo.eliminarPlan(id: p.id) }
                        await cargar()
                    }
                }
            }
        }
    }
}

/// Detalle de un plan: 🗑️ nombre, tienda y cantidad por producto.
struct DetallePlan: View {
    let planId: Int
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var plan: Plan?
    @State private var items: [Item] = []
    @State private var tiendas: [Tienda] = []
    @State private var cargando = true
    @State private var agregando = false
    @State private var agregandoUno = false
    /// Tienda ya elegida para el próximo «agregar» (el «＋» de cada tienda); nil = sin elegir.
    @State private var tiendaParaAgregar: Int?
    @State private var editando: Item?
    @State private var textoDescripcion = ""
    /// Tiendas abiertas en la lista (0 = «Sin tienda»). Empiezan todas plegadas.
    @State private var tiendasAbiertas: Set<Int> = []

    private func cargar() async {
        await avisos.intentar {
            plan = try await conexion.repo.plan(id: planId)
            items = try await conexion.repo.itemsPlan(planId: planId)
            tiendas = try await conexion.repo.tiendas()
        }
        cargando = false
    }

    private func hacer(_ f: @escaping () async throws -> Void) {
        Task {
            await avisos.intentar(f)
            await cargar()
        }
    }

    var body: some View {
        Group {
            if cargando {
                ProgressView()
            } else if items.isEmpty {
                Vacio(icono: "text.badge.plus",
                      texto: "El plan está vacío.\nAgregá un producto con ＋ o varios desde la lista.",
                      boton: "Agregar producto") { tiendaParaAgregar = nil; agregandoUno = true }
            } else {
                List {
                    ForEach(agruparPorTienda(items)) { g in
                        let abierta = tiendasAbiertas.contains(g.id)
                        Section {
                            if abierta {
                                ForEach(g.items) { it in fila(it) }
                            }
                        } header: {
                            EncabezadoPlegable(titulo: g.nombre, abierto: abierta, detalle: "\(g.items.count) producto(s)",
                                               alTocar: {
                                                   // Acordeón: abrir una tienda repliega las demás.
                                                   if abierta { tiendasAbiertas.remove(g.id) } else { tiendasAbiertas = [g.id] }
                                               },
                                               alAgregar: {
                                                   tiendaParaAgregar = g.id == 0 ? nil : g.id
                                                   agregandoUno = true
                                               },
                                               descripcionAgregar: "Agregar producto en \(g.nombre)")
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(plan?.nombre ?? "Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { barra }
        .task { await cargar() }
        .sheet(isPresented: $agregando) { selector }
        .sheet(isPresented: $agregandoUno) {
            HojaRenglonPlan(excluir: Set(items.map(\.productoId)), tiendaInicial: tiendaParaAgregar) { r in agregar([r]) }
        }
        .pedirTexto(editando?.producto ?? "Descripción",
                    presente: Binding(get: { editando != nil }, set: { if !$0 { editando = nil } }),
                    texto: $textoDescripcion, etiqueta: "Descripción: marca, tamaño, detalle…") { d in
            if let it = editando {
                hacer { try await conexion.repo.cambiarDescripcionPlan(itemId: it.id, descripcion: d) }
            }
        }
    }

    private func fila(_ it: Item) -> some View {
        HStack(spacing: 8) {
            Button {
                hacer { try await conexion.repo.quitarDePlan(itemId: it.id) }
            } label: { Image(systemName: "trash").foregroundStyle(.red) }
                .buttonStyle(.borderless)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    NumeroFila(numero: numerarPorTienda(items)[it.id]) // v1.25.0: 1, 2, 3… en todo el plan
                    Text(it.producto).font(.body.weight(.medium))
                    IconoOrigen(origen: it.origen)
                }
                TextoDescripcion(texto: it.descripcion) { editarDescripcion(it) }
            }
            Spacer()
            BotonMoverTienda(tiendas: tiendas, tiendaId: it.tiendaId) { t in
                // Se queda en la tienda en la que se estaba trabajando (el contador de la otra tienda sube).
                hacer { try await conexion.repo.cambiarTiendaPlan(itemId: it.id, tiendaId: t) }
            }
            ControlCantidad(valor: it.cantidad, unidad: it.unidad) { v in
                hacer { try await conexion.repo.cambiarCantidadPlan(itemId: it.id, cantidad: v) }
            }
        }
    }

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
        if !items.isEmpty {
            ToolbarItem(placement: .primaryAction) {
                let ids = agruparPorTienda(items).map(\.id)
                BotonOjo(todoAbierto: ids.allSatisfy(tiendasAbiertas.contains)) { alternarTodos(&tiendasAbiertas, ids) }
            }
        }
        ToolbarItem(placement: .primaryAction) {
            BotonMas(descripcion: "Agregar producto") { tiendaParaAgregar = nil; agregandoUno = true }
        }
        ToolbarItem(placement: .primaryAction) {
            Button { agregando = true } label: { Label("Desde la lista", systemImage: "text.badge.plus") }.tint(ColorIcono.nota)
        }
        if !items.isEmpty && !tiendas.isEmpty {
            ToolbarItem(placement: .secondaryAction) {
                Menu {
                    Button("Sin tienda") { todos(nil) }
                    ForEach(tiendas) { t in Button(t.nombre) { todos(t.id) } }
                } label: { Label { Text("Tienda para todos") } icon: { IconoTienda(tamano: 22) } }.tint(ColorIcono.tienda)
            }
        }
    }

    private var selector: some View {
        SelectorProductos(titulo: "Agregar al plan", yaIncluidos: Set(items.map(\.productoId)),
                          alAgregar: { _ in }, alAgregarRenglones: { rs in agregar(rs) })
    }

    /// Agrega al plan lo pedido en la ventana (producto, tienda, cantidad y descripción) y abre esas tiendas.
    private func agregar(_ renglones: [RenglonPlan]) {
        tiendasAbiertas = Set(renglones.map { $0.tiendaId ?? 0 }) // las demás se repliegan
        let repo = conexion.repo
        hacer { try await agregarRenglonesAPlan(repo, planId: planId, renglones) }
    }

    private func editarDescripcion(_ it: Item) {
        textoDescripcion = it.descripcion
        editando = it
    }

    private func todos(_ tiendaId: Int?) {
        tiendasAbiertas = [tiendaId ?? 0]
        let lista = items
        hacer {
            for it in lista { try await conexion.repo.cambiarTiendaPlan(itemId: it.id, tiendaId: tiendaId) }
        }
    }
}
