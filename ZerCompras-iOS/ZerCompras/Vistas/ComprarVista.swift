// «Comprar»: elegir un plan (o ninguno), registrar la fecha y la moneda, marcar lo comprado con los dos
// checkboxes (izquierda y derecha, siempre iguales), anotar cantidad y precio y «Cerrar compra» (como comprar.dart).
import SwiftUI

struct ComprarVista: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @State private var cargando = true
    @State private var compra: Compra?
    @State private var items: [Item] = []
    @State private var tiendas: [Tienda] = []
    @State private var planes: [Plan] = []
    @State private var monedas: [Moneda] = []
    @State private var total: Double = 0
    @State private var agregando = false
    /// Tienda en la que quedan los próximos productos agregados (el «＋» de cada tienda); nil = sin tienda.
    @State private var tiendaParaAgregar: Int?
    @State private var cancelando = false
    @State private var preguntaPendientes: Int?
    @State private var confirmarCierre = false
    @State private var cierre: Compra?
    @State private var cierreConPlanNuevo = false
    @State private var detalleCerrada: Int?
    /// Tiendas abiertas en la lista (0 = «Sin tienda»). Empiezan todas plegadas.
    @State private var tiendasAbiertas: Set<Int> = []

    /// Los productos agrupados por tienda (en orden alfabético; «Sin tienda» al final).
    private var gruposPorTienda: [GrupoTienda] { agruparPorTienda(items) }

    private var repo: Almacen { conexion.repo }

    private func cargar() async {
        await avisos.intentar {
            let c = try await repo.compraAbierta()
            compra = c
            tiendas = try await repo.tiendas()
            monedas = try await repo.monedas()
            if let c {
                items = try await repo.itemsCompra(compraId: c.id)
                total = try await repo.totalMarcado(compraId: c.id)
                planes = try await repo.planesActivos()
            } else {
                items = []
                total = 0
                planes = try await repo.planesActivos()
            }
        }
        cargando = false
    }

    @State private var planPedido: Int?? = nil

    /// Cambia el plan que se está comprando: descarta la compra abierta (el plan anterior queda como estaba) y
    /// empieza la del plan elegido, con la misma fecha y moneda. nil = comprar sin plan.
    private func cambiarPlan(_ nuevo: Int?) {
        guard let c = compra, nuevo != c.planId else { return }
        if items.contains(where: { $0.comprado || $0.precio != nil }) {
            planPedido = .some(nuevo) // se pide confirmación
        } else {
            hacerCambioDePlan(nuevo)
        }
    }

    private func hacerCambioDePlan(_ nuevo: Int?) {
        guard let c = compra else { return }
        tiendasAbiertas = []
        hacer {
            try await repo.cancelarCompra(compraId: c.id)
            _ = try await repo.iniciarCompra(planId: nuevo, fecha: c.fecha, monedaId: c.monedaId)
        }
    }

    private func hacer(_ f: @escaping () async throws -> Void) {
        Task {
            await avisos.intentar(f)
            await cargar()
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if cargando {
                    ProgressView()
                } else if let c = compra {
                    abierta(c)
                } else {
                    elegirPlan
                }
            }
            .navigationTitle(tituloApp)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TituloBarra() }
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } // sin título centrado
                ToolbarItem(placement: .topBarLeading) { BotonSincronizar() }
                if compra != nil {
                    if !items.isEmpty {
                        ToolbarItem(placement: .primaryAction) {
                            let ids = gruposPorTienda.map(\.id)
                            BotonOjo(todoAbierto: ids.allSatisfy(tiendasAbiertas.contains)) { alternarTodos(&tiendasAbiertas, ids) }
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        BotonMas(descripcion: "Agregar no planeado") { tiendaParaAgregar = nil; agregando = true }
                    }
                    ToolbarItem(placement: .secondaryAction) {
                        Button(role: .destructive) { cancelando = true } label: { Label("Cancelar compra", systemImage: "xmark.bin") }
                    }
                }
            }
            .task { await cargar() }
            .tecladoListo()
            .sheet(isPresented: $agregando) {
                if let c = compra {
                    SelectorProductos(titulo: "Agregar a la compra", yaIncluidos: Set(items.map(\.productoId))) { ids in
                        let tienda = tiendaParaAgregar
                        tiendasAbiertas.insert(tienda ?? 0)
                        hacer {
                            _ = try await repo.agregarACompra(compraId: c.id, productoIds: Array(ids))
                            if let tienda {
                                for it in try await repo.itemsCompra(compraId: c.id)
                                where ids.contains(it.productoId) && it.tiendaId == nil {
                                    try await repo.cambiarTiendaCompra(itemId: it.id, tiendaId: tienda)
                                }
                            }
                        }
                    }
                }
            }
            .confirmationDialog("En esta compra hay productos marcados o con precio; al cambiar de plan se descartan. Se empieza el plan elegido con la misma fecha y moneda; el anterior queda como estaba.",
                                isPresented: Binding(get: { planPedido != nil }, set: { if !$0 { planPedido = nil } }),
                                titleVisibility: .visible) {
                Button("Cambiar de plan", role: .destructive) {
                    if let p = planPedido { hacerCambioDePlan(p) }
                }
                Button("Volver", role: .cancel) {}
            }
            .confirmationDialog("Se descarta \(compra.map { numeroCompra($0.numero) } ?? "la compra") con todo lo marcado. El plan queda como estaba.",
                                isPresented: $cancelando, titleVisibility: .visible) {
                Button("Descartar compra", role: .destructive) {
                    guard let c = compra else { return }
                    hacer { try await repo.cancelarCompra(compraId: c.id) }
                }
                Button("Volver", role: .cancel) {}
            }
            .alert("Cerrar compra", isPresented: Binding(get: { preguntaPendientes != nil },
                                                         set: { if !$0 { preguntaPendientes = nil } })) {
                Button("Volver", role: .cancel) {}
                Button("No") { cerrar(aPlanNuevo: false) }
                Button("Sí, agregar") { cerrar(aPlanNuevo: true) }
            } message: {
                Text("Hay \(preguntaPendientes ?? 0) producto(s) que no se compraron.\n\n¿Querés agregarlos a un Plan de Compra Nuevo?")
            }
            .alert("Cerrar compra", isPresented: $confirmarCierre) {
                Button("Volver", role: .cancel) {}
                Button("Cerrar compra") { cerrar(aPlanNuevo: false) }
            } message: {
                Text("Total gastado: \(montoConMoneda(total, compra?.monedaSimbolo ?? "S/"))\n¿Cerrar \(compra.map { numeroCompra($0.numero) } ?? "")?")
            }
            .alert(cierre.map { numeroCompra($0.numero) } ?? "", isPresented: Binding(get: { cierre != nil },
                                                                                  set: { if !$0 { cierre = nil } })) {
                Button("Ver detalle") { detalleCerrada = cierre?.id }
                Button("Listo", role: .cancel) {}
            } message: {
                if let k = cierre {
                    Text("Cerrada: \(fecha(k.cerrada ?? Date()))\nTotal gastado: \(montoConMoneda(k.total, k.monedaSimbolo))"
                        + (cierreConPlanNuevo ? "\n\nLos productos no comprados quedaron en el plan «Pendientes de \(numeroCompra(k.numero))»." : ""))
                }
            }
            .navigationDestination(item: $detalleCerrada) { id in DetalleCompra(compraId: id) }
        }
    }

    // ------------------------------------------------------------ elegir plan

    private var elegirPlan: some View {
        List {
            Section {
                Text("Se registra la fecha de hoy y podrás agregar productos que no estaban planeados.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } header: { Text("¿Qué plan vas a comprar?").font(.headline).textCase(nil) }
            Section {
                if planes.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No hay planes activos").font(.headline)
                        Text("Podés crear uno en «Planear» o comprar sin plan.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                ForEach(planes) { p in
                    Button {
                        hacer { _ = try await repo.iniciarCompra(planId: p.id, fecha: nil, monedaId: nil) }
                    } label: {
                        HStack {
                            Image(systemName: "checklist").foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading) {
                                Text(p.nombre).foregroundStyle(.primary)
                                Text("\(p.cantidadItems) producto(s) · creado \(fecha(p.creado))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(ColorIcono.info)
                        }
                    }
                }
            }
            Section {
                Button {
                    hacer { _ = try await repo.iniciarCompra(planId: nil, fecha: nil, monedaId: nil) }
                } label: { Label("Comprar sin plan", systemImage: "cart.badge.plus") }.tint(ColorIcono.agregar)
            }
        }
        .refreshable { await cargar() }
    }

    // ------------------------------------------------------------ compra abierta

    private func abierta(_ c: Compra) -> some View {
        let comprados = items.filter(\.comprado).count
        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) { Text(numeroCompra(c.numero)).font(.headline); IconoOrigen(origen: c.origen) }
                    // El plan que se está comprando: tocarlo permite elegir otro de los planes activos.
                    Menu {
                        Button { cambiarPlan(nil) } label: {
                            if c.planId == nil { Label("Sin plan", systemImage: "checkmark") } else { Text("Sin plan") }
                        }
                        ForEach(planes) { p in
                            Button { cambiarPlan(p.id) } label: {
                                if c.planId == p.id { Label(p.nombre, systemImage: "checkmark") } else { Text(p.nombre) }
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text(c.planNombre.map { "Plan: \($0)" } ?? "Sin plan")
                            Image(systemName: "chevron.down").font(.caption2).foregroundStyle(ColorIcono.info)
                        }
                        .font(.caption)
                    }
                }
                Spacer()
                DatePicker("Fecha", selection: Binding(get: { c.fecha }, set: { f in
                    hacer { try await repo.cambiarFechaCompra(compraId: c.id, fecha: f) }
                }), displayedComponents: .date)
                .labelsHidden()
                Menu {
                    ForEach(monedas) { m in
                        Button("\(m.simbolo)  \(m.nombre) (\(m.codigo))") {
                            hacer { try await repo.cambiarMonedaCompra(compraId: c.id, monedaId: m.id) }
                        }
                    }
                } label: {
                    Label { Text("\(c.monedaSimbolo) \(c.monedaCodigo)") } icon: { Image(systemName: "banknote").foregroundStyle(ColorIcono.moneda) }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                }
            }
            .padding(.horizontal).padding(.vertical, 8)
            .background(Color(.secondarySystemBackground))

            if items.isEmpty {
                Vacio(icono: "basket", texto: "Esta compra no tiene productos.", boton: "Agregar productos") { tiendaParaAgregar = nil; agregando = true }
            } else {
                List {
                    ForEach(gruposPorTienda) { g in
                        let abierta = tiendasAbiertas.contains(g.id)
                        let hechos = g.items.filter(\.comprado).count
                        Section {
                            if abierta {
                                ForEach(g.items) { it in fila(it, simbolo: c.monedaSimbolo) }
                                    .onDelete { indices in
                                        let quitar = indices.map { g.items[$0].id }
                                        items.removeAll { quitar.contains($0.id) }
                                        hacer { for id in quitar { try await repo.quitarDeCompra(itemId: id) } }
                                    }
                            }
                        } header: {
                            EncabezadoPlegable(titulo: g.nombre, abierto: abierta,
                                               // Subtotal de la tienda: lo ya comprado ahí (misma regla que el Total).
                                               detalle: "\(hechos) de \(g.items.count) · \(montoConMoneda(g.items.filter(\.comprado).reduce(0) { $0 + ($1.precio ?? 0) }, c.monedaSimbolo))",
                                               completo: hechos == g.items.count,
                                               alTocar: {
                                                   if abierta { tiendasAbiertas.remove(g.id) } else { tiendasAbiertas.insert(g.id) }
                                               },
                                               alAgregar: {
                                                   tiendaParaAgregar = g.id == 0 ? nil : g.id
                                                   agregando = true
                                               },
                                               descripcionAgregar: "Agregar producto en \(g.nombre)")
                        }
                    }
                }
                .listStyle(.plain)
            }

            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(comprados) de \(items.count) comprados").font(.caption).foregroundStyle(.secondary)
                    Text("Total: \(montoConMoneda(total, c.monedaSimbolo))").font(.title3.weight(.semibold))
                }
                Spacer()
                Button { pedirCierre(c) } label: { Label("Cerrar compra", systemImage: "lock") }.tint(ColorIcono.info)
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal).padding(.vertical, 10)
        }
    }

    /// Cancelar (X roja, a la izquierda de cada producto): no se compra / deshace lo confirmado. Apagada si no hay
    /// nada que deshacer.
    private func botonCancelar(_ it: Item) -> some View {
        Button { marcar(it, false) } label: {
            Image(systemName: "xmark").font(.title3.weight(.black)).foregroundStyle(.red)
                .opacity(it.comprado ? 1 : 0.35)
                .frame(width: 30, height: 30)
        }
        .buttonStyle(.borderless)
        .disabled(!it.comprado)
        .accessibilityLabel("Cancelar: no se compra")
    }

    /// Salvar (ícono azul de guardar, a la derecha de cada producto): confirma que se compró; confirmado, queda resaltado.
    private func botonSalvar(_ it: Item) -> some View {
        Button { marcar(it, true) } label: {
            Image("Guardar").resizable().frame(width: 24, height: 24)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color.blue.opacity(it.comprado ? 0.2 : 0)))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(it.comprado ? "Comprado" : "Salvar: comprado")
    }

    private func fila(_ it: Item, simbolo: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            botonCancelar(it)
            VStack(alignment: .leading, spacing: 2) {
                Button { marcar(it, !it.comprado) } label: {
                    HStack {
                        NumeroFila(numero: numerarPorTienda(items)[it.id]) // v1.25.0: 1, 2, 3… en toda la compra
                        Text(it.producto)
                            .font(.body.weight(.medium))
                            .strikethrough(it.comprado)
                            .foregroundStyle(.primary)
                        IconoOrigen(origen: it.origen)
                        if !it.planeado {
                            Text("no planeado").font(.caption2).foregroundStyle(.purple)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                TextoDescripcion(texto: it.descripcion)
                HStack(spacing: 8) {
                    CampoNumero(etiqueta: "Cantidad", sufijo: it.unidad, valor: it.cantidad, decimales: false,
                                permitirVacio: false) { v in
                        guard let v else { return }
                        hacer { try await repo.cambiarCantidadCompra(itemId: it.id, cantidad: v) }
                    }
                    .frame(maxWidth: .infinity)
                    CampoNumero(etiqueta: "Precio", prefijo: simbolo, valor: it.precio) { v in
                        hacer { try await repo.cambiarPrecio(itemId: it.id, precio: v) }
                    }
                    .frame(maxWidth: .infinity)
                    // Resuelto (marcado) / pendiente: el mismo estado que Salvar y Cancelar.
                    casilla(it)
                    BotonMoverTienda(tiendas: tiendas, tiendaId: it.tiendaId) { t in
                        tiendasAbiertas.insert(t ?? 0) // que se vea a dónde pasó
                        hacer { try await repo.cambiarTiendaCompra(itemId: it.id, tiendaId: t) }
                    }
                }
            }
            botonSalvar(it)
        }
        .padding(.vertical, 0)
        .listRowBackground(it.comprado ? Color.accentColor.opacity(0.10) : nil)
        .listRowInsets(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
    }

    /// Las dos casillas (izquierda y derecha) muestran y cambian lo mismo.
    private func casilla(_ it: Item) -> some View {
        Button { marcar(it, !it.comprado) } label: {
            Image(systemName: it.comprado ? "checkmark.square.fill" : "square")
                .font(.title2)
                .foregroundStyle(it.comprado ? ColorIcono.agregar : ColorIcono.info)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.borderless)
    }

    private func marcar(_ it: Item, _ valor: Bool) {
        // Respuesta inmediata en pantalla; después se graba.
        if let i = items.firstIndex(where: { $0.id == it.id }) { items[i].comprado = valor }
        hacer { try await repo.marcarComprado(itemId: it.id, comprado: valor) }
    }

    private func pedirCierre(_ c: Compra) {
        Task {
            var faltan = 0
            guard await avisos.intentar({
                faltan = try await repo.pendientes(compraId: c.id)
                total = try await repo.totalMarcado(compraId: c.id)
            }) else { return }
            if faltan > 0 { preguntaPendientes = faltan } else { confirmarCierre = true }
        }
    }

    private func cerrar(aPlanNuevo: Bool) {
        guard let c = compra else { return }
        Task {
            var resultado: CierreCompra?
            let ok = await avisos.intentar {
                resultado = try await repo.cerrarCompra(compraId: c.id, pendientesAPlanNuevo: aPlanNuevo)
            }
            await cargar()
            if ok, let r = resultado {
                cierreConPlanNuevo = r.planNuevoId != nil
                cierre = try? await repo.compra(id: r.compraId)
            }
        }
    }
}
