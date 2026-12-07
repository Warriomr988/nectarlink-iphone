import SwiftUI

/// Ajustes: tema, PC conectado y la explicación honesta de lo que esta
/// app NO puede hacer en iPhone (y por qué).
struct AjustesView: View {
    @EnvironmentObject private var cliente: ClientePC
    @AppStorage("tema") private var tema: TemaApariencia = .sistema

    var body: some View {
        NavigationStack {
            List {
                Section("Apariencia") {
                    Picker("Tema", selection: $tema) {
                        ForEach(TemaApariencia.allCases, id: \.self) { tema in
                            Text(tema.rawValue).tag(tema)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("PC conectado") {
                    if let servidor = cliente.servidor {
                        LabeledContent("Nombre", value: servidor.nombre)
                        LabeledContent("Dirección", value: servidor.direccionBase)
                        LabeledContent("Cómo se encontró", value: servidor.esDescubierto ? "Bonjour (automático)" : "Escrita a mano")
                        Button(role: .destructive) {
                            cliente.servidor = nil
                        } label: {
                            Label("Desconectar", systemImage: "xmark.circle")
                        }
                    } else {
                        Text("Sin PC conectado. Ve a Inicio para buscar tu PC en la Wi-Fi.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                if let servidor = cliente.servidor {
                    Section("Página web del PC") {
                        Link(destination: servidor.urlBase ?? URL(string: "http://localhost:8080")!) {
                            Label("Abrir en Safari", systemImage: "safari")
                        }
                        Text("Es la misma página que abre el código QR del programa del PC.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Lo que esta app no puede hacer en iPhone") {
                    Text("iOS no permite a ninguna app de terceros lo que NectarLink hace en Android. Por eso esta versión no puede:")
                        .font(.subheadline)
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Ver ni responder notificaciones de otras apps", systemImage: "bell.slash")
                        Label("Leer ni enviar SMS o WhatsApp", systemImage: "message.slash")
                        Label("Ver ni contestar llamadas", systemImage: "phone.slash")
                        Label("Mostrar la pantalla del iPhone en el PC", systemImage: "rectangle.on.rectangle.slash")
                        Label("Sincronizar el portapapeles sola en segundo plano", systemImage: "doc.on.clipboard")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    Text("Lo que sí hace: archivos en ambos sentidos, respaldo de fotos y portapapeles manual, todo por tu Wi-Fi y sin nube.")
                        .font(.subheadline)
                }
                Section("Acerca de") {
                    LabeledContent("Versión", value: "1.0 (1)")
                    LabeledContent("Servidor", value: "pc-iphone-transfer (Rust)")
                    Text("Inspirada en NectarLink (thtbee/nectarlink), adaptada a lo que iOS permite. Proyecto independiente, sin afiliación con NectarLink.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ajustes")
        }
    }
}
