// «Sincronizar»: la dirección de la Mac y el botón para sincronizar (como lib/pantallas/servidor.dart).
import SwiftUI

struct ServidorVista: View {
    @EnvironmentObject var conexion: Conexion
    @EnvironmentObject var avisos: Avisos
    @Environment(\.dismiss) private var cerrar
    @State private var direccion = ""
    @State private var resultado: String?
    @State private var resultadoOk = false

    var body: some View {
        Form {
            Section {
                LogoZer(lado: 72).frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            Section {
                Text("Cada equipo guarda sus propios datos. Al sincronizar, este equipo le manda a la Mac lo que ella no "
                    + "tiene y se trae lo que le falta: solo se suma, no se pisa ni se borra nada.")
                    .font(.subheadline)
                HStack(spacing: 14) {
                    Label { Text("Mac") } icon: { IconoOrigen(origen: "mac") }
                    Label { Text("iPhone") } icon: { IconoOrigen(origen: "iphone") }
                    Label { Text("iPad") } icon: { IconoOrigen(origen: "ipad") }
                }
                .font(.footnote)
            }
            Section {
                TextField("mi-mac.local", text: $direccion)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await sincronizar() } }
                Button {
                    Task { await sincronizar() }
                } label: {
                    HStack {
                        Label("Sincronizar ahora", systemImage: "arrow.triangle.2.circlepath").foregroundStyle(ColorIcono.sincronizar)
                        if conexion.sincronizando { Spacer(); ProgressView() }
                    }
                }
                .disabled(conexion.sincronizando)
                if let u = conexion.ultimaSincronizacion {
                    Text("Última sincronización: \(fechaHora(u))").font(.footnote).foregroundStyle(.secondary)
                }
            } header: {
                Text("Dirección de la Mac")
            } footer: {
                Text("La muestra la app de la Mac en Maestros → Sincronizar: «mi-mac.local» en la misma red Wi-Fi, o el "
                    + "nombre de la Mac en Tailscale fuera de casa. ZerShopping tiene que estar abierta en la Mac.")
            }
            if let resultado {
                Section { Text(resultado).foregroundStyle(resultadoOk ? Color.accentColor : .red) }
            }
        }
        .navigationTitle("Sincronizar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
        .onAppear {
            if let u = conexion.direccionMac {
                direccion = (u.host ?? "") + (u.port.map { $0 == 3003 ? "" : ":\($0)" } ?? "")
            }
        }
    }

    private func sincronizar() async {
        guard let u = Remoto.leerDireccionMac(direccion) else {
            resultado = "Escribí la dirección de la Mac, por ejemplo mi-mac.local"
            resultadoOk = false
            return
        }
        conexion.guardarDireccionMac(u)
        do {
            let texto = textoResultado(try await conexion.sincronizar(direccion: u))
            resultado = texto
            resultadoOk = true
            avisos.mostrar(texto)
        } catch {
            resultado = error.localizedDescription
            resultadoOk = false
        }
    }
}
