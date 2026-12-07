import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import Photos

/// Archivos del PC (carpeta Compartidos) y archivos ya descargados en
/// este iPhone. Descarga con reanudación, subida de archivos y de fotos
/// y videos, y exportación a la app Archivos con el botón Compartir.
struct ArchivosView: View {
    @EnvironmentObject private var cliente: ClientePC
    @State private var archivosPC: [ArchivoCompartido] = []
    @State private var archivosLocales: [ArchivoLocal] = []
    @State private var cargando = false
    @State private var error: String?
    @State private var mensaje: String?
    @State private var mostrarImportador = false
    @State private var seleccionFotos: [PhotosPickerItem] = []
    @State private var descargandoNombre: String?

    var body: some View {
        NavigationStack {
            List {
                if !cliente.estaConectado {
                    Section {
                        Label("Sin PC conectado. Ve a Inicio y conecta tu PC primero.", systemImage: "wifi.slash")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                if cliente.subiendo {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Subiendo al PC…", systemImage: "arrow.up.circle")
                            ProgressView(value: cliente.progresoSubida)
                        }
                    }
                }
                Section("Archivos del PC para descargar") {
                    if cargando {
                        ProgressView("Cargando…")
                    } else if archivosPC.isEmpty {
                        Text("No hay archivos. Copia archivos a la carpeta «Compartidos» del PC.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(archivosPC) { archivo in
                            filaPC(archivo)
                        }
                    }
                }
                Section("En este iPhone") {
                    if archivosLocales.isEmpty {
                        Text("Aún no has descargado nada. Los archivos que bajes del PC quedan aquí.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(archivosLocales) { local in
                            filaLocal(local)
                        }
                    }
                }
                if let error {
                    Section {
                        Text(error).foregroundStyle(.red).font(.footnote)
                    }
                }
                if let mensaje {
                    Section {
                        Text(mensaje).foregroundStyle(.secondary).font(.footnote)
                    }
                }
            }
            .navigationTitle("Archivos")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { mostrarImportador = true } label: {
                            Label("Elegir archivos", systemImage: "doc")
                        }
                        PhotosPicker(selection: $seleccionFotos, matching: .any(of: [.images, .videos])) {
                            Label("Fotos y videos", systemImage: "photo")
                        }
                    } label: {
                        Label("Enviar al PC", systemImage: "square.and.arrow.up")
                    }
                    .disabled(!cliente.estaConectado)
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        Task { await cargarTodo() }
                    } label: {
                        Label("Actualizar", systemImage: "arrow.clockwise")
                    }
                    .disabled(!cliente.estaConectado)
                }
            }
            .task { await cargarTodo() }
            .fileImporter(isPresented: $mostrarImportador, allowedContentTypes: [UTType.item], allowsMultipleSelection: true) { resultado in
                Task { await subirDesdeImportador(resultado) }
            }
            .onChange(of: seleccionFotos) { items in
                guard !items.isEmpty else { return }
                seleccionFotos = []
                Task { await subirDesdeFotos(items) }
            }
        }
    }

    // MARK: - Filas

    private func filaPC(_ archivo: ArchivoCompartido) -> some View {
        HStack(spacing: 12) {
            Image(systemName: archivo.iconoSistema)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(archivo.nombre)
                    .font(.subheadline)
                    .lineLimit(2)
                Text("\(Formato.tamano(archivo.tamano)) · \(Formato.fecha(archivo.fechaModificacion))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if cliente.descargando && descargandoNombre == archivo.nombre {
                ProgressView(value: cliente.progresoDescarga)
                    .frame(width: 70)
            } else {
                Button("Descargar") {
                    descargandoNombre = archivo.nombre
                    Task { await descargar(archivo) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private func filaLocal(_ local: ArchivoLocal) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "iphone")
                .foregroundStyle(.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(local.nombre)
                    .font(.subheadline)
                    .lineLimit(2)
                Text("\(Formato.tamano(local.tamano)) · \(Formato.fechaCorta(local.fecha))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ShareLink(item: local.url, preview: SharePreview(local.nombre)) {
                Label("Compartir", systemImage: "square.and.arrow.up")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .swipeActions {
            Button(role: .destructive) {
                try? FileManager.default.removeItem(at: local.url)
                refrescarLocales()
            } label: {
                Label("Borrar", systemImage: "trash")
            }
        }
    }

    // MARK: - Carga

    private func cargarTodo() async {
        refrescarLocales()
        guard cliente.estaConectado else { return }
        cargando = true
        error = nil
        do {
            archivosPC = try await cliente.listarArchivos()
        } catch {
            self.error = error.localizedDescription
        }
        cargando = false
    }

    private func refrescarLocales() {
        let carpeta = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]) else {
            archivosLocales = []
            return
        }
        archivosLocales = urls.compactMap { url in
            guard let valores = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
                  let tamano = valores.fileSize else { return nil }
            return ArchivoLocal(
                nombre: url.lastPathComponent,
                url: url,
                tamano: UInt64(tamano),
                fecha: valores.contentModificationDate ?? Date()
            )
        }.sorted { $0.nombre.lowercased() < $1.nombre.lowercased() }
    }

    // MARK: - Descargar

    private func descargar(_ archivo: ArchivoCompartido) async {
        error = nil
        mensaje = nil
        do {
            let url = try await cliente.descargar(archivo)
            mensaje = "Descargado: \(url.lastPathComponent)."
            refrescarLocales()
        } catch {
            self.error = error.localizedDescription
        }
        descargandoNombre = nil
    }

    // MARK: - Subir

    private func subirDesdeImportador(_ resultado: Result<[URL], Error>) async {
        guard cliente.estaConectado else { return }
        switch resultado {
        case .failure(let error):
            self.error = error.localizedDescription
        case .success(let urls):
            var paraSubir: [ArchivoParaSubir] = []
            for url in urls {
                guard url.startAccessingSecurityScopedResource() else { continue }
                defer { url.stopAccessingSecurityScopedResource() }
                let temporal = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
                do {
                    try FileManager.default.copyItem(at: url, to: temporal)
                    paraSubir.append(ArchivoParaSubir(urlArchivo: temporal, nombre: url.lastPathComponent))
                } catch {
                    self.error = "No se pudo leer \(url.lastPathComponent)."
                }
            }
            await subir(paraSubir)
        }
    }

    private func subirDesdeFotos(_ items: [PhotosPickerItem]) async {
        guard cliente.estaConectado else { return }
        var paraSubir: [ArchivoParaSubir] = []
        let respaldo = RespaldoFotos()
        for item in items {
            guard let identificador = item.itemIdentifier else { continue }
            let recursos = PHAsset.fetchAssets(withLocalIdentifiers: [identificador], options: nil)
            guard let asset = recursos.firstObject else { continue }
            do {
                let (url, nombre) = try await respaldo.exportarRecurso(asset)
                paraSubir.append(ArchivoParaSubir(urlArchivo: url, nombre: nombre))
            } catch {
                self.error = "No se pudo leer una foto o video."
            }
        }
        await subir(paraSubir)
    }

    private func subir(_ archivos: [ArchivoParaSubir]) async {
        guard !archivos.isEmpty else { return }
        error = nil
        mensaje = nil
        do {
            let respuesta = try await cliente.subir(archivos)
            for url in archivos { try? FileManager.default.removeItem(at: url.urlArchivo) }
            if respuesta.errores.isEmpty {
                mensaje = "Guardado en el PC: \(respuesta.guardados.joined(separator: ", "))."
            } else {
                mensaje = "Guardados: \(respuesta.guardados.joined(separator: ", ")). Errores: \(respuesta.errores.joined(separator: "; "))"
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
