import SwiftUI

/// Punto de entrada de la app. La navegación es por pestañas y el estado
/// compartido (PC conectado, descubrimiento, fotos, portapapeles) vive en
/// objetos de entorno para que todas las pantallas lo vean.
@main
struct NectarLinkIOSApp: App {
    @StateObject private var cliente = ClientePC()
    @StateObject private var descubrimiento = DescubrimientoPC()
    @StateObject private var respaldo = RespaldoFotos()
    @StateObject private var portapapeles = AlmacenPortapapeles()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(cliente)
                .environmentObject(descubrimiento)
                .environmentObject(respaldo)
                .environmentObject(portapapeles)
        }
    }
}
