import SwiftUI

/// Pantalla principal: estado de la conexión, PC encontrados por Bonjour
/// y conexión manual por IP. Estilo NectarLink: tarjetas grandes, acento
/// miel y estado claro de un vistazo.
struct InicioView: View {
    @EnvironmentObject private var cliente: ClientePC
    @EnvironmentObject private var descubrimiento: DescubrimientoPC
    @State private var mostrarConexionManual = false
    @State private var ipManual = ""
    @State private var puertoManual = "8080"
    @State private var mensaje: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    tarjetaEstado
                    tarjetaPC
                    tarjetaAyuda
                }
                .padding()
            }
            .navigationTitle("NectarLink")
            .sheet(isPresented: $mostrarConexionManual) { hojaConexionManual }
            .onAppear {
                if descubrimiento.servidores.isEmpty {
                    descubrimiento.buscar()
                }
            }
        }
    }

    // MARK: - Tarjeta de estado

    private var tarjetaEstado: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: cliente.estaConectado ? "desktopcomputer" : "wifi.slash")
                    .font(.largeTitle)
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(cliente.estaConectado ? Color.green.gradient : Color.gray.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 2) {
                    Text(cliente.estaConectado ? "Conectado" : "Sin conectar")
                        .font(.title3.bold())
                    Text(cliente.estaConectado
                         ? cliente.servidor?.descripcionCorta ?? ""
                         : "Tu PC y tu iPhone, en la misma Wi-Fi.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            if cliente.estaConectado {
                Button(role: .destructive) {
                    cliente.servidor = nil
                    mensaje = "Desconectado."
                } label: {
                    Label("Desconectar", systemImage: "xmark.circle")
                }
                .buttonStyle(.bordered)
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

    // MARK: - PC encontrados

    private var tarjetaPC: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Tu PC en esta Wi-Fi")
                    .font(.headline)
                Spacer()
                if descubrimiento.buscando {
                    ProgressView()
                } else {
                    Button("Buscar de nuevo") {
                        descubrimiento.buscar()
                    }
                    .font(.subheadline)
                }
            }
            if descubrimiento.servidores.isEmpty && !descubrimiento.buscando {
                Text("No se encontró ningún PC. Revisa que el programa esté abierto en el PC y que ambos estén en la misma Wi-Fi. También puedes escribir la dirección a mano.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(descubrimiento.servidores) { servidor in
                Button {
                    cliente.servidor = servidor
                    mensaje = "Conectado a \(servidor.nombre)."
                } label: {
                    HStack {
                        Image(systemName: "desktopcomputer")
                            .foregroundStyle(Color.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(servidor.nombre)
                                .font(.subheadline.bold())
                                .foregroundStyle(.primary)
                            Text("\(servidor.host):\(servidor.puerto)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if cliente.servidor?.id == servidor.id {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            if let error = descubrimiento.ultimoError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            Divider()
            Button {
                mostrarConexionManual = true
            } label: {
                Label("Escribir la dirección a mano", systemImage: "keyboard")
            }
            .font(.subheadline)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Ayuda rápida

    private var tarjetaAyuda: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cómo funciona")
                .font(.headline)
            Text("1. Abre el programa en el PC (muestra su dirección y un QR).\n2. Esta app encuentra el PC sola por la Wi-Fi.\n3. En Archivos descargas lo del PC y subes lo del iPhone.\n4. En Fotos respaldas tu carrete al PC.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Conexión manual

    private var hojaConexionManual: some View {
        NavigationStack {
            Form {
                Section("Dirección del PC") {
                    TextField("IP, por ejemplo 192.168.1.5", text: $ipManual)
                        .keyboardType(.decimalPad)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Puerto", text: $puertoManual)
                        .keyboardType(.numberPad)
                }
                Section {
                    Text("La dirección aparece en la ventana negra del programa del PC, por ejemplo http://192.168.1.5:8080. El puerto casi siempre es 8080.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Conectar a mano")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { mostrarConexionManual = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Conectar") {
                        let puerto = Int(puertoManual) ?? 8080
                        let servidor = ServidorPC(
                            nombre: "PC (\(ipManual))",
                            host: ipManual.trimmingCharacters(in: .whitespaces),
                            puerto: puerto,
                            esDescubierto: false
                        )
                        cliente.servidor = servidor
                        mensaje = "Conectado a \(servidor.host):\(servidor.puerto)."
                        mostrarConexionManual = false
                    }
                    .disabled(ipManual.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
