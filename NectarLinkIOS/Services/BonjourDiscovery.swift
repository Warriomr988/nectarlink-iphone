import Foundation

/// Busca el PC en la Wi-Fi por Bonjour/mDNS. El servidor Rust anuncia
/// "PC-iPhone" como `_pctransfer._tcp` y también como `_http._tcp`,
/// ambos en el puerto 8080. Requiere NSBonjourServices en el Info.plist
/// y el permiso de red local (el sistema lo pide la primera vez).
final class DescubrimientoPC: NSObject, ObservableObject {
    @Published var servidores: [ServidorPC] = []
    @Published var buscando = false
    @Published var ultimoError: String?

    private var navegadores: [NetServiceBrowser] = []
    private var serviciosResolviendo: [NetService] = []

    private let tipos = ["_pctransfer._tcp.", "_http._tcp."]

    func buscar() {
        detener()
        buscando = true
        servidores = []
        ultimoError = nil
        for tipo in tipos {
            let navegador = NetServiceBrowser()
            navegador.delegate = self
            navegador.schedule(in: .main, forMode: .common)
            navegador.searchForServices(ofType: tipo, inDomain: "local.")
            navegadores.append(navegador)
        }
        // La búsqueda continua gasta batería: se para a los 20 segundos.
        // El usuario puede pulsar "Buscar de nuevo" cuando quiera.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            self?.pararBusqueda()
        }
    }

    func detener() {
        pararBusqueda()
        for servicio in serviciosResolviendo {
            servicio.stop()
            servicio.remove(from: .main, forMode: .common)
        }
        serviciosResolviendo = []
    }

    private func pararBusqueda() {
        for navegador in navegadores {
            navegador.stop()
            navegador.remove(from: .main, forMode: .common)
        }
        navegadores = []
        buscando = false
    }

    /// Convierte un sockaddr (Data) en su IP en texto ("192.168.1.5").
    private func ipDeLaDireccion(_ datos: Data) -> String? {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let resultado = datos.withUnsafeBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return -1 }
            let direccion = base.assumingMemoryBound(to: sockaddr.self)
            return getnameinfo(direccion, socklen_t(datos.count), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
        }
        guard resultado == 0 else { return nil }
        return String(cString: host)
    }
}

extension DescubrimientoPC: NetServiceBrowserDelegate {
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        // _http._tcp lo anuncian muchos aparatos: solo nos interesa el nuestro.
        if service.type == "_http._tcp." && service.name != "PC-iPhone" {
            return
        }
        service.delegate = self
        service.schedule(in: .main, forMode: .common)
        service.resolve(withTimeout: 8)
        serviciosResolviendo.append(service)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        serviciosResolviendo.removeAll { $0 == service }
        servidores.removeAll { $0.nombre == service.name }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        ultimoError = "No se pudo buscar en la red local. Revisa el permiso de red local en Ajustes del iPhone."
        buscando = false
    }
}

extension DescubrimientoPC: NetServiceDelegate {
    func netServiceDidResolveAddress(_ sender: NetService) {
        defer { serviciosResolviendo.removeAll { $0 == sender } }
        guard let direcciones = sender.addresses else { return }
        for datos in direcciones {
            guard let ip = ipDeLaDireccion(datos) else { continue }
            // Nos quedamos con IPv4 (la que muestra el programa del PC).
            guard ip.contains(".") && !ip.contains(":") else { continue }
            let servidor = ServidorPC(nombre: sender.name, host: ip, puerto: sender.port, esDescubierto: true)
            if !servidores.contains(where: { $0.host == ip && $0.puerto == sender.port }) {
                servidores.append(servidor)
            }
            break
        }
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        serviciosResolviendo.removeAll { $0 == sender }
    }
}
