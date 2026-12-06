// Ventana para agregar un producto al plan: categoría → producto → cantidad → tienda (y descripción opcional)
// (como renglon_plan.dart). Se usa desde «＋» del plan y al marcar un producto en la lista grande (ahí el
// producto ya viene elegido).
import SwiftUI

/// Lo que se pidió para un renglón del plan.
struct RenglonPlan {
    let productoId: Int
    let tiendaId: Int?
    let cantidad: Double
    let descripcion: String
}

struct HojaRenglonPlan: View {
    /// Si viene, la categoría y el producto ya están elegidos (no se cambian acá).
    var producto: Producto? = nil
    /// Productos que ya están en el plan (no se ofrecen).
    var excluir: Set<Int> = []
    /// Valores para editar lo ya pedido.
    var inicial: RenglonPlan? = nil
    /// Tienda ya elegida (el «＋» de cada tienda).
    var tiendaInicial: Int? = nil
    let alGuardar: (RenglonPlan) -> Void

    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @Environment(\.dismiss) private var cerrar
    @State private var tipos: [Tipo] = []
    @State private var productos: [Producto] = []
    @State private var tiendas: [Tienda] = []
    @State private var tipoId = 0
    @State private var productoId = 0
    @State private var tiendaId = 0 // 0 = sin tienda
    @State private var textoCantidad = "1"
    @State private var descripcion = ""
    @State private var error: String?
    @State private var cargado = false

    /// Sin categoría elegida (0) se ofrecen todos; con categoría, solo los de esa categoría.
    private var delTipo: [Producto] {
        productos.filter { (tipoId == 0 || $0.tipoId == tipoId) && (!excluir.contains($0.id) || $0.id == producto?.id) }
    }

    private var elegido: Producto? { productos.first { $0.id == productoId } ?? producto }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let producto {
                        LabeledContent("Categoría", value: producto.tipoNombre)
                        LabeledContent("Producto", value: producto.nombre)
                    } else {
                        Picker("Categoría", selection: $tipoId) {
                            Text("Todas").tag(0)
                            ForEach(tipos) { t in Text(t.nombre).tag(t.id) }
                        }
                        if delTipo.isEmpty {
                            Text(tipoId == 0 ? "No quedan productos para agregar."
                                             : "No quedan productos de esta categoría para agregar.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Picker("Producto", selection: $productoId) {
                                Text("Elegí el producto").tag(0)
                                ForEach(delTipo) { p in Text(p.nombre).tag(p.id) }
                            }
                        }
                    }
                }
                Section {
                    HStack {
                        Text("Cantidad")
                        TextField("1", text: $textoCantidad)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        if let u = elegido?.unidad, !u.isEmpty { Text(u).foregroundStyle(.secondary) }
                    }
                    Picker("Tienda", selection: $tiendaId) {
                        Text("Sin tienda").tag(0)
                        ForEach(tiendas) { t in Text(t.nombre).tag(t.id) }
                    }
                    TextField("Descripción (opcional): marca, tamaño…", text: $descripcion)
                        .textInputAutocapitalization(.sentences)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Agregar al plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonCancelar { cerrar() } }
                ToolbarItem(placement: .confirmationAction) { BotonGuardar { guardar() } }
            }
            .tecladoListo()
            .onChange(of: tipoId) { _, _ in
                if producto == nil && !delTipo.contains(where: { $0.id == productoId }) { productoId = 0 }
            }
            .onChange(of: productoId) { _, nuevo in
                // Elegir el producto también fija su categoría.
                if producto == nil, let p = productos.first(where: { $0.id == nuevo }) { tipoId = p.tipoId }
            }
            .task {
                if cargado { return }
                cargado = true
                await avisos.intentar {
                    tipos = try await conexion.repo.tipos()
                    productos = try await conexion.repo.productos()
                    tiendas = try await conexion.repo.tiendas()
                }
                if let producto {
                    tipoId = producto.tipoId
                    productoId = producto.id
                }
                if let tiendaInicial { tiendaId = tiendaInicial }
                if let inicial {
                    tiendaId = inicial.tiendaId ?? 0
                    textoCantidad = cantidad(inicial.cantidad)
                    descripcion = inicial.descripcion
                }
            }
        }
    }

    private func guardar() {
        if productoId == 0 { error = "Elegí el producto."; return }
        guard let v = leerNumero(textoCantidad), v > 0 else {
            error = "La cantidad debe ser mayor que cero."
            return
        }
        alGuardar(RenglonPlan(productoId: productoId, tiendaId: tiendaId == 0 ? nil : tiendaId, cantidad: v,
                              descripcion: descripcion.trimmingCharacters(in: .whitespacesAndNewlines)))
        cerrar()
    }
}

/// Agrega al plan lo pedido en la ventana: el producto y, si hace falta, su tienda, cantidad y descripción.
func agregarRenglonesAPlan(_ repo: Almacen, planId: Int, _ renglones: [RenglonPlan]) async throws {
    if renglones.isEmpty { return }
    // Primero se agregan sin tienda (así entran todos de una vez) y después se completa cada renglón.
    _ = try await repo.agregarAPlan(planId: planId, productoIds: renglones.map(\.productoId), tiendaId: nil)
    let items = try await repo.itemsPlan(planId: planId)
    for r in renglones {
        for it in items where it.productoId == r.productoId {
            if let t = r.tiendaId, it.tiendaId != t { try await repo.cambiarTiendaPlan(itemId: it.id, tiendaId: t) }
            if r.cantidad != it.cantidad { try await repo.cambiarCantidadPlan(itemId: it.id, cantidad: r.cantidad) }
            if !r.descripcion.isEmpty { try await repo.cambiarDescripcionPlan(itemId: it.id, descripcion: r.descripcion) }
        }
    }
}
