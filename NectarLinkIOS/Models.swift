import Foundation

// MARK: - Servidor (PC) descubierto o escrito a mano

struct ServidorPC: Identifiable, Equatable, Hashable {
    let id = UUID()
    var nombre: String
    var host: String
    var puerto: Int
    var esDescubierto: Bool

    /// Ejemplo: http://192.168.1.5:8080
    var direccionBase: String { "http://\(host):\(puerto)" }
    var urlBase: URL? { URL(string: direccionBase) }

    var descripcionCorta: String { "\(nombre) · \(host):\(puerto)" }
}

// MARK: - Archivo de la carpeta Compartidos del PC

/// Coincide con el JSON de GET /api/archivos del servidor Rust:
/// [{"nombre": "informe.docx", "tamano": 12345, "modificado": 1730000000}]
struct ArchivoCompartido: Identifiable, Decodable, Equatable {
    let nombre: String
    let tamano: UInt64
    let modificado: UInt64

    var id: String { nombre }

    var fechaModificacion: Date {
        Date(timeIntervalSince1970: TimeInterval(modificado))
    }

    private var extensionMinusculas: String {
        (nombre as NSString).pathExtension.lowercased()
    }

    var esImagen: Bool {
        ["jpg", "jpeg", "png", "heic", "gif", "webp", "bmp"].contains(extensionMinusculas)
    }

    var esVideo: Bool {
        ["mp4", "mov", "mkv", "avi", "m4v", "webm"].contains(extensionMinusculas)
    }

    var esDocumento: Bool {
        ["doc", "docx", "xls", "xlsx", "pdf", "ppt", "pptx", "txt"].contains(extensionMinusculas)
    }

    var iconoSistema: String {
        if esImagen { return "photo" }
        if esVideo { return "film" }
        if esDocumento { return "doc.text" }
        return "doc"
    }
}

// MARK: - Respuesta de POST /subir del servidor Rust

struct RespuestaSubida: Decodable {
    let guardados: [String]
    let errores: [String]
}

// MARK: - Archivo descargado en este iPhone

/// Un archivo que ya bajó del PC y quedó en la carpeta Documentos de la app.
struct ArchivoLocal: Identifiable {
    let id = UUID()
    let nombre: String
    let url: URL
    let tamano: UInt64
    let fecha: Date
}

// MARK: - Formato de tamaños y fechas

enum Formato {
    static func tamano(_ bytes: UInt64) -> String {
        let valor = Double(bytes)
        if valor < 1024 { return "\(bytes) B" }
        if valor < 1024 * 1024 { return String(format: "%.1f KB", valor / 1024) }
        if valor < 1024 * 1024 * 1024 { return String(format: "%.1f MB", valor / (1024 * 1024)) }
        return String(format: "%.2f GB", valor / (1024 * 1024 * 1024))
    }

    static func fecha(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: "es_CO")
        formato.dateStyle = .medium
        formato.timeStyle = .short
        return formato.string(from: fecha)
    }

    static func fechaCorta(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: "es_CO")
        formato.dateStyle = .short
        formato.timeStyle = .short
        return formato.string(from: fecha)
    }
}
