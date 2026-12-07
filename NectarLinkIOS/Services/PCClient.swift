import Foundation

enum ErrorPC: LocalizedError {
    case sinServidor
    case respuestaNoValida
    case servidor(codigo: Int)
    case portapapelesNoDisponible
    case descargaCancelada

    var errorDescription: String? {
        switch self {
        case .sinServidor:
            return "No hay ningún PC conectado. Busca el PC o escribe su dirección."
        case .respuestaNoValida:
            return "El PC respondió algo inesperado."
        case .servidor(let codigo):
            return "El PC devolvió el código \(codigo)."
        case .portapapelesNoDisponible:
            return "Esta versión del programa del PC aún no tiene portapapeles. Puedes copiar el texto a mano."
        case .descargaCancelada:
            return "Descarga cancelada."
        }
    }
}

struct ArchivoParaSubir {
    let urlArchivo: URL
    let nombre: String
}

/// Cliente HTTP del servidor Rust del PC.
/// Endpoints que usa (ver pc-iphone-transfer/src/main.rs):
///   GET  /api/archivos         -> [{"nombre": "...", "tamano": 123, "modificado": 1730000000}]
///   GET  /descargar/{nombre}   -> archivo, con Range y 206 para reanudar
///   POST /subir                -> multipart, campo "archivos"
///   GET  /qr.svg               -> QR de la dirección del PC
///   GET/POST /api/portapapeles -> PROPUESTO, aún no existe en el servidor
///                                 (ver README: "Cambios propuestos al servidor")
final class ClientePC: NSObject, ObservableObject {
    @Published var servidor: ServidorPC?
    @Published var progresoSubida: Double = 0
    @Published var progresoDescarga: Double = 0
    @Published var subiendo = false
    @Published var descargando = false

    private var urlBase: URL? { servidor?.urlBase }

    var estaConectado: Bool { servidor != nil }

    // MARK: - Listar archivos

    func listarArchivos() async throws -> [ArchivoCompartido] {
        guard let base = urlBase else { throw ErrorPC.sinServidor }
        let (datos, respuesta) = try await URLSession.shared.data(from: base.appendingPathComponent("api/archivos"))
        guard let http = respuesta as? HTTPURLResponse, http.statusCode == 200 else {
            throw ErrorPC.servidor(codigo: (respuesta as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return try JSONDecoder().decode([ArchivoCompartido].self, from: datos)
    }

    // MARK: - Descargar con reanudación por rangos

    private var sesionDescarga: URLSession?
    private var archivoDescargando: ArchivoCompartido?
    private var destinoDescarga: URL?
    private var bytesYaDescargados: UInt64 = 0
    private var continuacionDescarga: CheckedContinuation<URL, Error>?
    private var descargaResuelta = false

    /// Descarga un archivo a la carpeta Documentos de la app. Si ya existe
    /// una parte descargada, pide el resto con `Range` y la continúa.
    func descargar(_ archivo: ArchivoCompartido) async throws -> URL {
        guard let base = urlBase else { throw ErrorPC.sinServidor }
        let carpeta = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let destino = carpeta.appendingPathComponent(archivo.nombre)
        let yaDescargado = tamanoEnDisco(de: destino)

        var peticion = URLRequest(url: urlDescarga(base: base, nombre: archivo.nombre))
        if yaDescargado > 0 && yaDescargado < archivo.tamano {
            peticion.setValue("bytes=\(yaDescargado)-", forHTTPHeaderField: "Range")
        }

        archivoDescargando = archivo
        destinoDescarga = destino
        bytesYaDescargados = (yaDescargado > 0 && yaDescargado < archivo.tamano) ? yaDescargado : 0
        descargaResuelta = false

        await MainActor.run {
            self.descargando = true
            self.progresoDescarga = archivo.tamano > 0 ? Double(self.bytesYaDescargados) / Double(archivo.tamano) : 0
        }

        return try await withCheckedThrowingContinuation { (continuacion: CheckedContinuation<URL, Error>) in
            self.continuacionDescarga = continuacion
            let sesion = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            self.sesionDescarga = sesion
            sesion.downloadTask(with: peticion).resume()
        }
    }

    func cancelarDescarga() {
        sesionDescarga?.invalidateAndCancel()
        resolverDescarga(con: .failure(ErrorPC.descargaCancelada))
    }

    private func resolverDescarga(con resultado: Result<URL, Error>) {
        guard !descargaResuelta else { return }
        descargaResuelta = true
        let continuacion = continuacionDescarga
        continuacionDescarga = nil
        sesionDescarga?.finishTasksAndInvalidate()
        sesionDescarga = nil
        Task { @MainActor in
            self.descargando = false
            self.progresoDescarga = 0
        }
        continuacion?.resume(with: resultado)
    }

    /// URL de descarga con el nombre ya codificado (sin doble codificación).
    private func urlDescarga(base: URL, nombre: String) -> URL {
        let codificado = nombre.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? nombre
        return URL(string: base.absoluteString + "/descargar/" + codificado) ?? base
    }

    private func tamanoEnDisco(de url: URL) -> UInt64 {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? UInt64) ?? 0
    }

    // MARK: - Subida (multipart, con progreso)

    private var sesionSubida: URLSession?
    private var continuacionSubida: CheckedContinuation<RespuestaSubida, Error>?
    private var subidaResuelta = false
    private var datosRespuestaSubida = Data()

    func subir(_ archivos: [ArchivoParaSubir]) async throws -> RespuestaSubida {
        guard let base = urlBase else { throw ErrorPC.sinServidor }
        let limite = "NectarLink-\(UUID().uuidString)"
        let cuerpo = try construirCuerpoMultipart(archivos: archivos, limite: limite)
        defer { try? FileManager.default.removeItem(at: cuerpo) }

        var peticion = URLRequest(url: base.appendingPathComponent("subir"))
        peticion.httpMethod = "POST"
        peticion.setValue("multipart/form-data; boundary=\(limite)", forHTTPHeaderField: "Content-Type")

        await MainActor.run {
            self.subiendo = true
            self.progresoSubida = 0
        }
        subidaResuelta = false
        datosRespuestaSubida = Data()

        return try await withCheckedThrowingContinuation { (continuacion: CheckedContinuation<RespuestaSubida, Error>) in
            self.continuacionSubida = continuacion
            let sesion = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            self.sesionSubida = sesion
            sesion.uploadTask(with: peticion, fromFile: cuerpo).resume()
        }
    }

    private func resolverSubida(con resultado: Result<RespuestaSubida, Error>) {
        guard !subidaResuelta else { return }
        subidaResuelta = true
        let continuacion = continuacionSubida
        continuacionSubida = nil
        sesionSubida?.finishTasksAndInvalidate()
        sesionSubida = nil
        Task { @MainActor in
            self.subiendo = false
            self.progresoSubida = 0
        }
        continuacion?.resume(with: resultado)
    }

    /// Escribe el cuerpo multipart en un archivo temporal, copiando cada
    /// archivo en trozos de 256 KiB para no cargarlo en memoria.
    private func construirCuerpoMultipart(archivos: [ArchivoParaSubir], limite: String) throws -> URL {
        let temporal = FileManager.default.temporaryDirectory
            .appendingPathComponent("subida-\(UUID().uuidString).bin")
        _ = FileManager.default.createFile(atPath: temporal.path, contents: nil)
        let destino = try FileHandle(forWritingTo: temporal)
        defer { try? destino.close() }
        for archivo in archivos {
            let nombreLimpio = archivo.nombre.replacingOccurrences(of: "\"", with: "'")
            var encabezado = "--\(limite)\r\n"
            encabezado += "Content-Disposition: form-data; name=\"archivos\"; filename=\"\(nombreLimpio)\"\r\n"
            encabezado += "Content-Type: application/octet-stream\r\n\r\n"
            try destino.write(contentsOf: Data(encabezado.utf8))
            let origen = try FileHandle(forReadingFrom: archivo.urlArchivo)
            defer { try? origen.close() }
            while true {
                guard let trozo = try origen.read(upToCount: 256 * 1024), !trozo.isEmpty else { break }
                try destino.write(contentsOf: trozo)
            }
            try destino.write(contentsOf: Data("\r\n".utf8))
        }
        try destino.write(contentsOf: Data("--\(limite)--\r\n".utf8))
        return temporal
    }

    // MARK: - Portapapeles (endpoint propuesto, ver README)

    /// Envía texto al PC. El servidor actual devuelve 404 porque el endpoint
    /// aún no existe: en ese caso se avisa con un error claro.
    func enviarPortapapeles(_ texto: String) async throws {
        guard let base = urlBase else { throw ErrorPC.sinServidor }
        var peticion = URLRequest(url: base.appendingPathComponent("api/portapapeles"))
        peticion.httpMethod = "POST"
        peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
        peticion.httpBody = try JSONEncoder().encode(["texto": texto])
        let (_, respuesta) = try await URLSession.shared.data(for: peticion)
        guard let http = respuesta as? HTTPURLResponse else { throw ErrorPC.respuestaNoValida }
        if http.statusCode == 404 { throw ErrorPC.portapapelesNoDisponible }
        guard (200...299).contains(http.statusCode) else { throw ErrorPC.servidor(codigo: http.statusCode) }
    }

    /// Lee el texto que el PC tenga guardado para el portapapeles.
    func recibirPortapapeles() async throws -> String {
        guard let base = urlBase else { throw ErrorPC.sinServidor }
        let (datos, respuesta) = try await URLSession.shared.data(from: base.appendingPathComponent("api/portapapeles"))
        guard let http = respuesta as? HTTPURLResponse else { throw ErrorPC.respuestaNoValida }
        if http.statusCode == 404 { throw ErrorPC.portapapelesNoDisponible }
        guard http.statusCode == 200 else { throw ErrorPC.servidor(codigo: http.statusCode) }
        let objeto = try JSONDecoder().decode([String: String].self, from: datos)
        return objeto["texto"] ?? ""
    }
}

// MARK: - Delegado de URLSession (descargas, subidas y progreso)

extension ClientePC: URLSessionDownloadDelegate {
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let destino = destinoDescarga else {
            resolverDescarga(con: .failure(ErrorPC.respuestaNoValida))
            return
        }
        // Si pedimos un rango y el servidor respondió 200 en vez de 206
        // (no lo respetó), el archivo temporal trae el archivo completo y
        // NO se debe añadir al trozo que ya teníamos.
        let codigo = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        let reanudar = bytesYaDescargados > 0 && codigo == 206
        do {
            if reanudar {
                // Reanudación: el servidor mandó solo el resto (206), lo
                // añadimos al final del archivo que ya teníamos.
                let destinoHandle = try FileHandle(forWritingTo: destino)
                defer { try? destinoHandle.close() }
                try destinoHandle.seekToEnd()
                let origen = try FileHandle(forReadingFrom: location)
                defer { try? origen.close() }
                while true {
                    guard let trozo = try origen.read(upToCount: 256 * 1024), !trozo.isEmpty else { break }
                    try destinoHandle.write(contentsOf: trozo)
                }
            } else {
                if FileManager.default.fileExists(atPath: destino.path) {
                    try FileManager.default.removeItem(at: destino)
                }
                try FileManager.default.moveItem(at: location, to: destino)
            }
            resolverDescarga(con: .success(destino))
        } catch {
            resolverDescarga(con: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let archivo = archivoDescargando, archivo.tamano > 0 else { return }
        let total = Double(bytesYaDescargados) + Double(totalBytesWritten)
        let progreso = min(1, total / Double(archivo.tamano))
        Task { @MainActor in self.progresoDescarga = progreso }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        // Respuesta JSON de la subida (POST /subir).
        datosRespuestaSubida.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        let progreso = Double(totalBytesSent) / Double(totalBytesExpectedToSend)
        Task { @MainActor in self.progresoSubida = progreso }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            let codigo = (error as NSError).code
            if continuacionDescarga != nil {
                resolverDescarga(con: .failure(codigo == NSURLErrorCancelled ? ErrorPC.descargaCancelada : error))
            }
            if continuacionSubida != nil {
                resolverSubida(con: .failure(error))
            }
            return
        }
        // Sin error: si hay una subida pendiente, su respuesta JSON llegó
        // por didReceive y se procesa aquí.
        if continuacionSubida != nil {
            let codigo = (task.response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(codigo) else {
                resolverSubida(con: .failure(ErrorPC.servidor(codigo: codigo)))
                return
            }
            do {
                let respuesta = try JSONDecoder().decode(RespuestaSubida.self, from: datosRespuestaSubida)
                resolverSubida(con: .success(respuesta))
            } catch {
                resolverSubida(con: .failure(error))
            }
        }
    }
}
