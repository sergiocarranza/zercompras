// Compras cerradas: «Compra # xxxx · Cerrada: dd/mm/aaaa · total gastado» y su detalle (como historial.dart).
// v1.24.0: cada compra se puede archivar (deslizando o con el menú, preguntando antes): deja de verse, salvo con
// «Ver archivadas».
import SwiftUI

struct HistorialVista: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var todas: [Compra]?
    @State private var verArchivadas = false
    @State private var aArchivar: Compra?
    /// v1.27.0: compras desplegadas (tocar la fila) y sus productos ya leídos.
    @State private var abiertas: Set<Int> = []
    @State private var productos: [Int: [Item]] = [:]

    private func alternar(_ c: Compra) {
        if abiertas.contains(c.id) { abiertas.remove(c.id); return }
        Task {
            if productos[c.id] == nil {
                await avisos.intentar { productos[c.id] = try await conexion.repo.itemsCompra(compraId: c.id) }
            }
            abiertas.insert(c.id)
        }
    }

    private func cargar() async {
        await avisos.intentar {
            todas = try await conexion.repo.comprasCerradas()
            var leidos: [Int: [Item]] = [:]
            for id in abiertas { leidos[id] = try await conexion.repo.itemsCompra(compraId: id) }
            productos = leidos
        }
    }

    private var compras: [Compra]? { todas?.filter { verArchivadas || !$0.archivada } }
    private var cantidadArchivadas: Int { todas?.filter(\.archivada).count ?? 0 }

    private func archivar(_ c: Compra, _ archivada: Bool) {
        Task {
            if await avisos.intentar({ try await conexion.repo.archivarCompra(compraId: c.id, archivada: archivada) }) {
                avisos.mostrar(archivada ? "\(numeroCompra(c.numero)) archivada." : "\(numeroCompra(c.numero)) vuelve al Historial.")
            }
            await cargar()
        }
    }

    /// Total general por moneda: «S/ 120.00 · US$ 30.00».
    private var totalGeneral: String {
        var orden: [String] = []
        var suma: [String: Double] = [:]
        for c in compras ?? [] {
            if suma[c.monedaSimbolo] == nil { orden.append(c.monedaSimbolo) }
            suma[c.monedaSimbolo, default: 0] += c.total
        }
        return orden.map { montoConMoneda(suma[$0]!, $0) }.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            Group {
                if let compras {
                    if compras.isEmpty {
                        Vacio(icono: "list.bullet.rectangle",
                              texto: cantidadArchivadas > 0
                                  ? "No hay compras a la vista.\n\(cantidadArchivadas) archivada(s): tocá el ícono de archivo, arriba, para verlas."
                                  : "Todavía no hay compras cerradas.")
                    } else {
                        List {
                            Section {
                                ForEach(compras) { c in
                                    // v1.27.0: sin flecha; tocar la fila despliega sus productos por tienda, con subtotal.
                                    VStack(alignment: .leading, spacing: 4) {
                                        EncabezadoCompra(compra: c) { if c.archivada { archivar(c, false) } else { aArchivar = c } }
                                        if abiertas.contains(c.id), let items = productos[c.id] {
                                            Divider()
                                            let comprados = items.filter(\.comprado)
                                            let noComprados = items.filter { !$0.comprado }
                                            if !comprados.isEmpty { ProductosPorTienda(items: comprados, simbolo: c.monedaSimbolo) }
                                            if !noComprados.isEmpty {
                                                Text("No comprados (\(noComprados.count))").font(.caption.weight(.semibold))
                                                    .foregroundStyle(.secondary).padding(.top, 8)
                                                ProductosPorTienda(items: noComprados)
                                            }
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture { alternar(c) }
                                        .listRowBackground(c.archivada ? Color(.secondarySystemBackground) : nil)
                                        .swipeActions(edge: .trailing) {
                                            if c.archivada {
                                                Button { archivar(c, false) } label: { Label("Desarchivar", systemImage: "tray.and.arrow.up") }
                                                    .tint(ColorIcono.recibo)
                                            } else {
                                                Button { aArchivar = c } label: { Label("Archivar", systemImage: "archivebox") }
                                                    .tint(ColorIcono.recibo)
                                            }
                                        }
                                        .contextMenu {
                                            if c.archivada {
                                                Button { archivar(c, false) } label: { Label("Desarchivar", systemImage: "tray.and.arrow.up") }
                                            } else {
                                                Button { aArchivar = c } label: { Label("Archivar…", systemImage: "archivebox") }
                                            }
                                        }
                                }
                            } header: {
                                Text("\(compras.count) compra(s) · \(totalGeneral) en total").textCase(nil)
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TituloBarra() }
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } // sin título centrado
                ToolbarItem(placement: .topBarLeading) { BotonSincronizar() }
                // Ver u ocultar las archivadas (solo si hay alguna).
                if cantidadArchivadas > 0 {
                    ToolbarItem(placement: .primaryAction) {
                        // v1.26.0: el ícono de archivar, visible en la barra (no en el menú «···»), con la cantidad.
                        Button { verArchivadas.toggle() } label: {
                            HStack(spacing: 3) {
                                IconoArchivar(tamano: 24).opacity(verArchivadas ? 1 : 0.85)
                                if !verArchivadas { Text("\(cantidadArchivadas)").font(.caption.weight(.bold)) }
                            }
                        }
                        .accessibilityLabel(verArchivadas ? "Ocultar archivadas" : "Ver archivadas (\(cantidadArchivadas))")
                    }
                }
            }
            .confirmationDialog("¿Archivar \(aArchivar.map { numeroCompra($0.numero) } ?? "")?",
                                isPresented: Binding(get: { aArchivar != nil }, set: { if !$0 { aArchivar = nil } }),
                                titleVisibility: .visible, presenting: aArchivar) { c in
                Button("Archivar") { archivar(c, true) }
                Button("Cancelar", role: .cancel) {}
            } message: { _ in
                Text("Deja de verse en el Historial. No se borra nada: se puede ver y desarchivar con «Ver archivadas».")
            }
            .task { await cargar() }
        }
    }
}

struct EncabezadoCompra: View {
    let compra: Compra
    /// v1.26.0: botón con el ícono de archivar (pregunta antes); en una archivada, desarchiva.
    var alArchivar: (() -> Void)? = nil
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(numeroCompra(compra.numero)).font(.headline)
                    IconoOrigen(origen: compra.origen)
                    if compra.archivada { Text("Archivada").font(.caption2).foregroundStyle(ColorIcono.recibo) }
                }
                Text("Cerrada: \(fecha(compra.cerrada ?? compra.fecha))").font(.subheadline)
                Text("\(compra.cantidadComprados) de \(compra.cantidadItems) producto(s)"
                    + (compra.planNombre.map { " · \($0)" } ?? ""))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Total gastado").font(.caption2).foregroundStyle(.secondary)
                Text(montoConMoneda(compra.total, compra.monedaSimbolo)).font(.title3.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
            if let alArchivar {
                Button(action: alArchivar) { IconoArchivar(tamano: 28).opacity(compra.archivada ? 0.55 : 1) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(compra.archivada ? "Desarchivar" : "Archivar")
            }
        }
    }
}

struct DetalleCompra: View {
    let compraId: Int
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var compra: Compra?
    @State private var items: [Item] = []
    /// v1.25.0: los comprados van por tienda; cada tienda empieza replegada y se despliega al tocarla.
    @State private var tiendasAbiertas: Set<Int> = []

    var body: some View {
        List {
            if let c = compra {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(numeroCompra(c.numero)).font(.title3.weight(.semibold))
                            IconoOrigen(origen: c.origen, lado: 18)
                        }
                        Text("Fecha de compra: \(fecha(c.fecha))")
                        if let cerrada = c.cerrada { Text("Cerrada: \(fecha(cerrada))") }
                        if let p = c.planNombre { Text("Plan: \(p)") }
                        Text("Total gastado: \(montoConMoneda(c.total, c.monedaSimbolo)) (\(c.monedaCodigo))")
                            .font(.headline).foregroundStyle(Color.accentColor).padding(.top, 4)
                    }
                }
                let comprados = items.filter(\.comprado)
                let noComprados = items.filter { !$0.comprado }
                // v1.25.0: lo comprado, agrupado por tienda. Cada tienda muestra siempre su subtotal (suman el Total
                // gastado) y se despliega o repliega al tocarla; los productos van numerados 1, 2, 3…
                let numeros = numerarPorTienda(comprados)
                if !comprados.isEmpty {
                    Section { EmptyView() } header: { TituloSeccion(texto: "Comprados (\(comprados.count))") }
                }
                ForEach(agruparPorTienda(comprados)) { g in
                    let abierta = tiendasAbiertas.contains(g.id)
                    let subtotal = g.items.reduce(0) { $0 + ($1.precio ?? 0) }
                    Section {
                        if abierta { ForEach(g.items) { fila($0, c.monedaSimbolo, numero: numeros[$0.id]) } }
                    } header: {
                        EncabezadoPlegable(titulo: g.nombre, abierto: abierta,
                                           detalle: "\(g.items.count == 1 ? "1 producto" : "\(g.items.count) productos") · \(montoConMoneda(subtotal, c.monedaSimbolo))",
                                           alTocar: { if abierta { tiendasAbiertas.remove(g.id) } else { tiendasAbiertas.insert(g.id) } })
                    }
                }
                if !noComprados.isEmpty {
                    Section { ForEach(noComprados) { fila($0, c.monedaSimbolo) } } header: {
                        TituloSeccion(texto: "No comprados (\(noComprados.count))")
                    }
                }
            }
        }
        .navigationTitle(compra.map { numeroCompra($0.numero) } ?? "Compra")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await avisos.intentar {
                compra = try await conexion.repo.compra(id: compraId)
                items = try await conexion.repo.itemsCompra(compraId: compraId)
            }
        }
    }

    private func fila(_ it: Item, _ simbolo: String, numero: Int? = nil) -> some View {
        HStack {
            if let numero { NumeroFila(numero: numero) }
            Image(systemName: it.comprado ? "checkmark.square" : "square").foregroundStyle(it.comprado ? ColorIcono.agregar : ColorIcono.info)
            VStack(alignment: .leading) {
                HStack(spacing: 6) { Text(it.producto); IconoOrigen(origen: it.origen) }
                Text(((it.descripcion.isEmpty ? [String]() : [it.descripcion]) + [cantidadConUnidad(it.cantidad, it.unidad), it.tienda ?? "Sin tienda"]
                      + (it.planeado ? [] : ["no planeado"])).joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(it.precio.map { montoConMoneda($0, simbolo) } ?? "—")
        }
    }
}
