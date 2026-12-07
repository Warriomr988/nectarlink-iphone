import SwiftUI
import Photos

/// Respaldo del carrete al PC: cuenta las fotos y videos pendientes,
/// pide el permiso de fotos y sube solo lo que aún no está respaldado.
struct FotosView: View {
    @EnvironmentObject private var cliente: ClientePC
    @EnvironmentObject private var respaldo: RespaldoFotos
    @State private var mensaje: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    tarjetaEstado
                    tarjetaRespaldo
                    tarjetaNota
                }
                .padding()
            }
            .navigationTitle("Fotos")
            .task {
                if respaldo.estadoPermiso == .authorized || respaldo.estadoPermiso == .limited {
                    respaldo.contarPendientes()
                }
            }
        }
    }

    private var tarjetaEstado: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.largeTitle)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Carrete")
                        .font(.title3.bold())
                    Text(estadoPermisoTexto)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            if respaldo.estadoPermiso == .notDetermined {
                Button("Permitir acceso a fotos") {
                    Task {
                        let estado = await respaldo.pedirPermiso()
                        if estado == .authorized || estado == .limited {
                            respaldo.contarPendientes()
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            if respaldo.estadoPermiso == .denied || respaldo.estadoPermiso == .restricted {
                Text("El acceso a fotos está denegado. Actívalo en Ajustes del iPhone → NectarLink → Fotos.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var estadoPermisoTexto: String {
        switch respaldo.estadoPermiso {
        case .authorized:
            return "Acceso completo · \(respaldo.totalPendientes) por respaldar"
        case .limited:
            return "Acceso limitado · \(respaldo.totalPendientes) por respaldar"
        case .notDetermined:
            return "Aún no has dado el permiso"
        case .denied:
            return "Permiso denegado"
        case .restricted:
            return "Permiso restringido"
        @unknown default:
            return "Estado desconocido"
        }
    }

    private var tarjetaRespaldo: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Respaldo al PC")
                .font(.headline)
            Text("Copia tus fotos y videos nuevos a la carpeta «Recibidos» del PC. Las que ya se respaldaron no se vuelven a subir.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 24) {
                VStack(alignment: .leading) {
                    Text("\(respaldo.totalPendientes)")
                        .font(.title.bold())
                    Text("Pendientes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading) {
                    Text("\(respaldo.respaldadas)")
                        .font(.title.bold())
                    Text("En esta sesión")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            if respaldo.respaldando {
                ProgressView("Respaldando…")
            } else {
                Button {
                    Task { await respaldo.respaldarTodo(cliente: cliente) }
                } label: {
                    Label("Respaldar ahora", systemImage: "arrow.up.to.line")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!cliente.estaConectado || respaldo.totalPendientes == 0)
            }
            if !cliente.estaConectado {
                Text("Conecta tu PC en Inicio para respaldar.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let error = respaldo.ultimoError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if let mensaje {
                Text(mensaje)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var tarjetaNota: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Qué se respalda")
                .font(.headline)
            Text("Fotos y videos del carrete, con su nombre original. Los videos grandes pueden tardar: la subida va por Wi-Fi y se hace de uno en uno para no saturar la red.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
