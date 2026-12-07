import Foundation
import Photos
import AVFoundation

enum ErrorRespaldo: LocalizedError {
    case sinPermiso
    case noSePudoExportar

    var errorDescription: String? {
        switch self {
        case .sinPermiso:
            return "La app no tiene permiso para ver tus fotos. Actívalo en Ajustes del iPhone."
        case .noSePudoExportar:
            return "No se pudo exportar una foto o video."
        }
    }
}

/// Respaldo de fotos y videos del carrete al PC, por Wi-Fi.
/// Sube solo las fotos que aún no se han respaldado y guarda sus
/// identificadores en el iPhone, para no volver a subirlas.
final class RespaldoFotos: ObservableObject {
    @Published var estadoPermiso: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var totalPendientes = 0
    @Published var respaldadas = 0
    @Published var respaldando = false
    @Published var ultimoError: String?

    private let claveRespaldadas = "nectarlink-fotos-respaldadas-v1"

    private var identificadoresRespaldados: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: claveRespaldadas) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: claveRespaldadas) }
    }

    func pedirPermiso() async -> PHAuthorizationStatus {
        let estado = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        await MainActor.run { self.estadoPermiso = estado }
        return estado
    }

    /// Cuenta cuántas fotos y videos del carrete faltan por respaldar.
    func contarPendientes() {
        let recursos = PHAsset.fetchAssets(with: .any, options: nil)
        var pendientes = 0
        let respaldados = identificadoresRespaldados
        recursos.enumerateObjects { asset, _, _ in
            if !respaldados.contains(asset.localIdentifier) { pendientes += 1 }
        }
        totalPendientes = pendientes
    }

    /// Respalda todas las fotos y videos pendientes al PC.
    func respaldarTodo(cliente: ClientePC) async {
        guard estadoPermiso == .authorized || estadoPermiso == .limited else {
            await MainActor.run { self.ultimoError = ErrorRespaldo.sinPermiso.localizedDescription }
            return
        }
        await MainActor.run {
            self.respaldando = true
            self.respaldadas = 0
            self.ultimoError = nil
        }
        let recursos = PHAsset.fetchAssets(with: .any, options: nil)
        var pendientes: [PHAsset] = []
        let respaldados = identificadoresRespaldados
        recursos.enumerateObjects { asset, _, _ in
            if !respaldados.contains(asset.localIdentifier) { pendientes.append(asset) }
        }
        var hechos = Set<String>()
        var fallos = 0
        for asset in pendientes {
            do {
                let (url, nombre) = try await exportarRecurso(asset)
                let _ = try await cliente.subir([ArchivoParaSubir(urlArchivo: url, nombre: nombre)])
                try? FileManager.default.removeItem(at: url)
                hechos.insert(asset.localIdentifier)
                await MainActor.run { self.respaldadas += 1 }
            } catch {
                fallos += 1
            }
        }
        var guardados = identificadoresRespaldados
        guardados.formUnion(hechos)
        identificadoresRespaldados = guardados
        await MainActor.run {
            self.respaldando = false
            self.totalPendientes = max(0, self.totalPendientes - hechos.count)
            if fallos > 0 {
                self.ultimoError = "No se pudieron respaldar \(fallos) foto(s) o video(s). Revisa la Wi-Fi y vuelve a intentarlo."
            }
        }
    }

    /// Exporta un recurso del carrete a un archivo temporal y devuelve
    /// su URL junto con el nombre original del archivo. También lo usa
    /// la pantalla de Archivos para subir fotos y videos sueltos.
    func exportarRecurso(_ asset: PHAsset) async throws -> (URL, String) {
        let recursos = PHAssetResource.assetResources(for: asset)
        guard let recurso = recursos.first else { throw ErrorRespaldo.noSePudoExportar }
        let nombre = recurso.originalFilename
        let temporal = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + "-" + nombre)
        if asset.mediaType == .video {
            try await exportarVideo(asset, a: temporal)
        } else {
            let datos = try await datosDeImagen(asset)
            try datos.write(to: temporal)
        }
        return (temporal, nombre)
    }

    private func datosDeImagen(_ asset: PHAsset) async throws -> Data {
        try await withCheckedThrowingContinuation { (continuacion: CheckedContinuation<Data, Error>) in
            let opciones = PHImageRequestOptions()
            opciones.isNetworkAccessAllowed = true
            opciones.deliveryMode = .highQualityFormat
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: opciones) { datos, _, _, _ in
                if let datos = datos {
                    continuacion.resume(returning: datos)
                } else {
                    continuacion.resume(throwing: ErrorRespaldo.noSePudoExportar)
                }
            }
        }
    }

    private func exportarVideo(_ asset: PHAsset, a destino: URL) async throws {
        let avAsset = try await withCheckedThrowingContinuation { (continuacion: CheckedContinuation<AVAsset, Error>) in
            let opciones = PHVideoRequestOptions()
            opciones.isNetworkAccessAllowed = true
            opciones.deliveryMode = .highQualityFormat
            PHImageManager.default().requestAVAsset(forVideo: asset, options: opciones) { avAsset, _, _ in
                if let avAsset = avAsset {
                    continuacion.resume(returning: avAsset)
                } else {
                    continuacion.resume(throwing: ErrorRespaldo.noSePudoExportar)
                }
            }
        }
        if let urlAsset = avAsset as? AVURLAsset {
            try FileManager.default.copyItem(at: urlAsset.url, to: destino)
            return
        }
        guard let sesion = AVAssetExportSession(asset: avAsset, presetName: AVAssetExportPresetHighestQuality) else {
            throw ErrorRespaldo.noSePudoExportar
        }
        sesion.outputURL = destino
        sesion.outputFileType = .mp4
        await sesion.export()
        guard sesion.status == .completed else { throw ErrorRespaldo.noSePudoExportar }
    }
}
