// Elegir varios productos del maestro, agrupados por categoría (plegadas: se abren con un toque), con búsqueda
// (como selector_productos.dart). Con alAgregarRenglones (al planear), al marcar un producto se abre la ventana de
// tienda, cantidad y descripción.
import SwiftUI

struct SelectorProductos: View {
    let titulo: String
    /// Productos que ya están en la lista: se muestran marcados y deshabilitados.
    let yaIncluidos: Set<Int>
    let alAgregar: (Set<Int>) -> Void
    /// Al planear: se devuelve lo pedido para cada producto marcado (en lugar de alAgregar).
    var alAgregarRenglones: (([RenglonPlan]) -> Void)? = nil

    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @Environment(\.dismiss) private var cerrar
    @State private var productos: [Producto] = []
    @State private var elegidos: Set<Int> = []
    @State private var busqueda = ""
    @State private var nuevoProducto = false
    /// Categoría ya elegida para el próximo producto nuevo (el «＋» de cada categoría).
    @State private var tipoParaNuevo: Int?
    /// Categorías abiertas (al buscar se abren todas las que tienen resultados).
    @State private var abiertas: Set<String> = []
    /// Lo pedido en la ventana para cada producto marcado (solo al planear).
    @State private var detalles: [Int: RenglonPlan] = [:]
    @State private var pidiendo: Producto?

    private var visibles: [Producto] {
        let f = sinAcentos(busqueda)
        if f.isEmpty { return productos }
        return productos.filter { sinAcentos($0.nombre).contains(f) || sinAcentos($0.tipoNombre).contains(f) }
    }

    /// Grupos en el orden en que vienen (tipos en orden alfabético).
    private var grupos: [GrupoProductos] { agruparPorTipo(visibles) }

    private func cargar() async {
        await avisos.intentar { productos = try await conexion.repo.productos() }
    }

    var body: some View {
        NavigationStack {
            Group {
                if visibles.isEmpty && !productos.isEmpty {
                    Vacio(icono: "magnifyingglass", texto: "No hay productos que coincidan.",
                          boton: "Nuevo producto") { tipoParaNuevo = nil; nuevoProducto = true }
                } else {
                    List {
                        ForEach(grupos) { grupo in
                            let abierta = !busqueda.isEmpty || abiertas.contains(grupo.id)
                            let n = grupo.productos.filter { elegidos.contains($0.id) }.count
                            Section {
                                if abierta {
                                    ForEach(grupo.productos) { p in fila(p) }
                                }
                            } header: {
                                EncabezadoPlegable(titulo: grupo.id, abierto: abierta,
                                                   detalle: n == 0 ? "\(grupo.productos.count)"
                                                                   : "\(n) de \(grupo.productos.count) elegidos",
                                                   alTocar: {
                                                       if abiertas.contains(grupo.id) { abiertas.remove(grupo.id) } else { abiertas.insert(grupo.id) }
                                                   },
                                                   alAgregar: {
                                                       tipoParaNuevo = grupo.productos.first?.tipoId
                                                       nuevoProducto = true
                                                   },
                                                   descripcionAgregar: "Nuevo producto en \(grupo.id)")
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .searchable(text: $busqueda, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar producto o categoría")
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        if let alAgregarRenglones {
                            alAgregarRenglones(elegidos.sorted().map {
                                detalles[$0] ?? RenglonPlan(productoId: $0, tiendaId: nil, cantidad: 1, descripcion: "")
                            })
                        } else {
                            alAgregar(elegidos)
                        }
                        cerrar()
                    } label: {
                        // Listo: un tilde y cuántos se eligieron.
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark").foregroundStyle(ColorIcono.agregar)
                            if !elegidos.isEmpty { Text("\(elegidos.count)") }
                        }
                    }
                    .accessibilityLabel("Listo")
                    .disabled(elegidos.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    BotonMas(descripcion: "Nuevo producto") { tipoParaNuevo = nil; nuevoProducto = true }
                }
                if busqueda.isEmpty && !grupos.isEmpty {
                    ToolbarItem(placement: .bottomBar) {
                        let ids = grupos.map(\.id)
                        BotonOjo(todoAbierto: ids.allSatisfy(abiertas.contains)) { alternarTodos(&abiertas, ids) }
                    }
                }
            }
            .task { await cargar() }
            .sheet(isPresented: $nuevoProducto) {
                EditarProducto(producto: nil, nombreInicial: busqueda, tipoInicial: tipoParaNuevo) { id in
                    Task {
                        await cargar()
                        if let p = productos.first(where: { $0.id == id }) {
                            abiertas.insert(p.tipoNombre)
                            try? await Task.sleep(nanoseconds: 500_000_000) // que termine de cerrarse la hoja
                            marcar(p)
                        }
                    }
                }
            }
            .sheet(item: $pidiendo) { p in
                HojaRenglonPlan(producto: p, inicial: detalles[p.id]) { r in
                    detalles[p.id] = r
                    elegidos.insert(p.id)
                }
            }
        }
    }

    @ViewBuilder
    private func fila(_ p: Producto) -> some View {
        let ya = yaIncluidos.contains(p.id)
        let marcado = ya || elegidos.contains(p.id)
        Button {
            if elegidos.contains(p.id) {
                elegidos.remove(p.id)
                detalles[p.id] = nil
            } else {
                marcar(p)
            }
        } label: {
            HStack {
                Image(systemName: marcado ? "checkmark.square.fill" : "square")
                    .foregroundStyle(ya ? ColorIcono.info : ColorIcono.agregar)
                VStack(alignment: .leading) {
                    HStack(spacing: 6) {
                        Text(p.nombre).foregroundStyle(ya ? .secondary : .primary)
                        IconoOrigen(origen: p.origen)
                    }
                    if ya {
                        Text("Ya está en la lista").font(.caption).foregroundStyle(.secondary)
                    } else if let r = detalles[p.id] {
                        Text(([cantidadConUnidad(r.cantidad, p.unidad)] + (r.descripcion.isEmpty ? [] : [r.descripcion]))
                            .joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if !p.unidad.isEmpty { Text(p.unidad).font(.caption).foregroundStyle(.secondary) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(ya)
    }
}

extension SelectorProductos {
    /// Al planear, marcar un producto abre la ventana de tienda, cantidad y descripción.
    fileprivate func marcar(_ p: Producto) {
        if alAgregarRenglones != nil { pidiendo = p } else { elegidos.insert(p.id) }
    }
}

struct GrupoProductos: Identifiable {
    let id: String // nombre del tipo
    let productos: [Producto]
}

/// Agrupa por tipo respetando el orden de la lista (que ya viene ordenada por tipo y nombre).
func agruparPorTipo(_ lista: [Producto]) -> [GrupoProductos] {
    var orden: [String] = []
    var porTipo: [String: [Producto]] = [:]
    for p in lista {
        if porTipo[p.tipoNombre] == nil { orden.append(p.tipoNombre) }
        porTipo[p.tipoNombre, default: []].append(p)
    }
    return orden.map { GrupoProductos(id: $0, productos: porTipo[$0]!) }
}
