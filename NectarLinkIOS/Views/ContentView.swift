import SwiftUI

/// Tema de apariencia de la app, inspirado en los temas de NectarLink
/// (claro y oscuro; el acento miel va en el catálogo de recursos).
enum TemaApariencia: String, CaseIterable {
    case sistema = "Sistema"
    case claro = "Claro"
    case oscuro = "Oscuro"

    var esquema: ColorScheme? {
        switch self {
        case .sistema: return nil
        case .claro: return .light
        case .oscuro: return .dark
        }
    }
}

struct ContentView: View {
    @AppStorage("tema") private var tema: TemaApariencia = .sistema

    var body: some View {
        TabView {
            InicioView()
                .tabItem { Label("Inicio", systemImage: "house") }
            ArchivosView()
                .tabItem { Label("Archivos", systemImage: "folder") }
            FotosView()
                .tabItem { Label("Fotos", systemImage: "photo") }
            PortapapelesView()
                .tabItem { Label("Portapapeles", systemImage: "doc.on.clipboard") }
            AjustesView()
                .tabItem { Label("Ajustes", systemImage: "gear") }
        }
        .preferredColorScheme(tema.esquema)
    }
}
