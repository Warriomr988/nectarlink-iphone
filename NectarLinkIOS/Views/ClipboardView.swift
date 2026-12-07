import SwiftUI

/// Portapapeles manual entre el iPhone y el PC.
/// iOS no permite sincronizar el portapapeles en segundo plano como hace
/// NectarLink en Android: aquí el envío y la recepción son manuales.
/// El servidor Rust aún no tiene el endpoint /api/portapapeles: si el PC
/// responde 404, la app lo dice claro y el texto se puede copiar a mano.
struct PortapapelesView: View {
    @EnvironmentObject private var cliente: ClientePC
    @EnvironmentObject private var almacen: AlmacenPortapapeles
    @State private var texto = ""
    @State private var aviso: String?
    @State private var ocupado = false

    var body: some View {
        NavigationStack {
            List {
                Section("Texto") {
                    TextEditor(text: $texto)
                        .frame(minHeight: 120)
                    HStack {
                        Button("Pegar del portapapeles") {
                            if let copiado = almacen.textoActualDelPortapapeles() {
                                texto = copiado
                            } else {
                                aviso = "El portapapeles está vacío."
                            }
                        }
                        Spacer()
                        Button("Limpiar") { texto = "" }
                    }
                    .font(.subheadline)
                    HStack(spacing: 12) {
                        Button {
                            Task { await enviar() }
                        } label: {
                            Label("Enviar al PC", systemImage: "arrow.up.to.line")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(texto.isEmpty || ocupado || !cliente.estaConectado)
                        Button {
                            Task { await recibir() }
                        } label: {
                            Label("Recibir del PC", systemImage: "arrow.down.to.line")
                        }
                        .buttonStyle(.bordered)
                        .disabled(ocupado || !cliente.estaConectado)
                    }
                }
                if !cliente.estaConectado {
                    Section {
                        Text("Conecta tu PC en Inicio para enviar o recibir texto.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if let aviso {
                    Section {
                        Text(aviso)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Historial en este iPhone") {
                    if almacen.historial.isEmpty {
                        Text("Aún no hay textos guardados. Lo que envíes o recibas queda aquí.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(almacen.historial) { entrada in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entrada.texto)
                                    .font(.subheadline)
                                    .lineLimit(3)
                                Text("\(entrada.origen) · \(Formato.fechaCorta(entrada.fecha))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                almacen.copiarAlPortapapeles(entrada.texto)
                                aviso = "Copiado al portapapeles."
                            }
                        }
                    }
                }
            }
            .navigationTitle("Portapapeles")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Borrar historial") {
                        almacen.borrarHistorial()
                    }
                    .disabled(almacen.historial.isEmpty)
                }
            }
        }
    }

    private func enviar() async {
        ocupado = true
        aviso = nil
        do {
            try await cliente.enviarPortapapeles(texto)
            almacen.agregar(texto, origen: "iPhone")
            aviso = "Enviado al PC."
            texto = ""
        } catch {
            aviso = error.localizedDescription
        }
        ocupado = false
    }

    private func recibir() async {
        ocupado = true
        aviso = nil
        do {
            let recibido = try await cliente.recibirPortapapeles()
            if recibido.isEmpty {
                aviso = "El PC no tiene ningún texto guardado."
            } else {
                texto = recibido
                almacen.agregar(recibido, origen: "PC")
                almacen.copiarAlPortapapeles(recibido)
                aviso = "Texto recibido del PC y copiado al portapapeles."
            }
        } catch {
            aviso = error.localizedDescription
        }
        ocupado = false
    }
}
