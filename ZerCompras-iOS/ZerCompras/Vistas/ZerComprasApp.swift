// ZerShopping para iPhone/iPad (SwiftUI). Paralela a la app Flutter (~/ClaudeRoot/zercompras):
// mismas pantallas y mismos datos (base de este equipo o servidor central de Google Cloud).
import SwiftUI

@main
struct ZerComprasApp: App {
    @StateObject private var conexion = Conexion()
    @StateObject private var avisos = Avisos()
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environmentObject(conexion)
                .environmentObject(avisos)
                .task {
                    await conexion.abrir()
                    // Sincroniza solo con la Mac mientras la app está abierta.
                    conexion.alLlegarDatos = { [weak a = avisos] m in a?.mostrar(m) }
                    conexion.iniciarAutomatico()
                }
        }
        .onChange(of: fase) { _, f in
            if f == .active { conexion.iniciarAutomatico() } else if f == .background { conexion.detenerAutomatico() }
        }
    }
}

/// Mensajes cortos que aparecen abajo unos segundos (errores, confirmaciones).
@MainActor
final class Avisos: ObservableObject {
    @Published var mensaje: String?
    private var tarea: Task<Void, Never>?

    func mostrar(_ m: String) {
        mensaje = m
        tarea?.cancel()
        tarea = Task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if !Task.isCancelled { mensaje = nil }
        }
    }

    /// Ejecuta [f] y, si falla, muestra el mensaje. Devuelve true si salió bien.
    @discardableResult
    func intentar(_ f: () async throws -> Void) async -> Bool {
        do {
            try await f()
            return true
        } catch let e as ErrorZer {
            mostrar(e.mensaje)
        } catch {
            mostrar("Error: \(error.localizedDescription)")
        }
        return false
    }
}

struct Raiz: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos

    var body: some View {
        Group {
            if conexion.almacen != nil {
                Pestanas()
            } else if let error = conexion.error {
                VStack(spacing: 16) {
                    LogoZer(lado: 72)
                    Text(error).multilineTextAlignment(.center)
                    Button("Reintentar") { Task { await conexion.abrir() } }.buttonStyle(.borderedProminent)
                }
                .padding(24)
            } else {
                VStack(spacing: 28) {
                    LogoZer(lado: 112)
                    ProgressView()
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let m = avisos.mensaje {
                Text(m)
                    .font(.callout)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 70)
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onTapGesture { avisos.mensaje = nil }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: avisos.mensaje)
    }
}

struct Pestanas: View {
    @EnvironmentObject var conexion: Conexion
    @Environment(\.horizontalSizeClass) private var clase

    var body: some View {
        // Si una sincronización trae datos nuevos, cada pestaña se vuelve a cargar (sin cambiar de pestaña).
        // La barra de pestañas va siempre abajo y visible: en el iPad (iPadOS 18) se pondría arriba, por eso
        // la TabView se arma como en el iPhone (compacta) y cada pantalla recibe el tamaño real del equipo.
        TabView {
            PlanearVista().id(conexion.generacion)
                .environment(\.horizontalSizeClass, clase)
                .tabItem { Label { Text("Planear") } icon: { iconoPestana("square.and.pencil", .systemBlue) } }
            ComprarVista().id(conexion.generacion)
                .environment(\.horizontalSizeClass, clase)
                .tabItem { Label { Text("Comprar") } icon: { iconoPestana("cart", .systemGreen) } }
            HistorialVista().id(conexion.generacion)
                .environment(\.horizontalSizeClass, clase)
                .tabItem { Label { Text("Historial") } icon: { iconoPestana("list.bullet.rectangle", .white, contorno: true) } }
            MaestrosVista().id(conexion.generacion)
                .environment(\.horizontalSizeClass, clase)
                .tabItem { Label { Text("Maestros") } icon: { iconoPestana("shippingbox", .systemOrange) } }
        }
        .environment(\.horizontalSizeClass, .compact)
    }
}
