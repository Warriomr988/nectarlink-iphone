import Foundation
import UIKit

struct EntradaPortapapeles: Identifiable, Codable, Equatable {
    let id: UUID
    let texto: String
    let fecha: Date
    let origen: String // "iPhone" o "PC"

    init(texto: String, origen: String) {
        self.id = UUID()
        self.texto = texto
        self.fecha = Date()
        self.origen = origen
    }
}

/// Historial local del portapapeles (solo vive en el iPhone).
/// El envío y la recepción con el PC pasan por ClientePC y el endpoint
/// propuesto /api/portapapeles (ver README).
final class AlmacenPortapapeles: ObservableObject {
    @Published var historial: [EntradaPortapapeles] = []

    private let clave = "nectarlink-portapapeles-v1"
    private let maxEntradas = 50

    init() {
        cargar()
    }

    func textoActualDelPortapapeles() -> String? {
        UIPasteboard.general.string
    }

    func copiarAlPortapapeles(_ texto: String) {
        UIPasteboard.general.string = texto
    }

    func agregar(_ texto: String, origen: String) {
        let entrada = EntradaPortapapeles(texto: texto, origen: origen)
        historial.insert(entrada, at: 0)
        if historial.count > maxEntradas {
            historial = Array(historial.prefix(maxEntradas))
        }
        guardar()
    }

    func borrarHistorial() {
        historial = []
        guardar()
    }

    private func cargar() {
        guard let datos = UserDefaults.standard.data(forKey: clave),
              let entradas = try? JSONDecoder().decode([EntradaPortapapeles].self, from: datos) else { return }
        historial = entradas
    }

    private func guardar() {
        guard let datos = try? JSONEncoder().encode(historial) else { return }
        UserDefaults.standard.set(datos, forKey: clave)
    }
}
