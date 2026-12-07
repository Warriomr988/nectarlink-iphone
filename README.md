# NectarLink para iPhone

App nativa para iPhone (SwiftUI) que conecta con el programa de
transferencia PC ↔ iPhone hecho en Rust, por la Wi-Fi de casa, **sin
internet, sin nube y sin WhatsApp**. Inspirada en
[NectarLink](https://github.com/thtbee/nectarlink) (el programa que une
el teléfono Android con el PC), adaptada a lo que iOS permite.

> **GitHub ya está conectado**: la cuenta del usuario es **Warriomr988**
> y la instalación de la app de GitHub cubre sus repositorios, incluidos
> los privados. El siguiente paso es **crear el repositorio** (por
> ejemplo `Warriomr988/nectarlink-iphone`) y subir este código, para que
> GitHub Actions compile el `.ipa`. El repositorio **no está creado
> todavía**: se crea cuando el proyecto esté terminado y el usuario lo
> confirme.

---

## Qué hace la app

- **Encuentra el PC sola**: busca en la Wi-Fi por Bonjour/mDNS el
  servicio `_pctransfer._tcp` (y `_http._tcp`) que anuncia el programa
  del PC con el nombre «PC-iPhone». También se puede escribir la IP a
  mano como respaldo.
- **Archivos en ambos sentidos**: lista los archivos de la carpeta
  `Compartidos` del PC y los descarga al iPhone **con reanudación**
  (si se corta la descarga, continúa donde quedó). Sube archivos del
  iPhone al PC (selector de archivos y fotos/videos) con barra de
  progreso. Los archivos descargados quedan en la app y se pueden
  exportar a la app **Archivos** con el botón Compartir.
- **Respaldo de fotos**: sube al PC las fotos y videos nuevos del
  carrete, con su nombre original, y no vuelve a subir los que ya están
  respaldados.
- **Portapapeles manual**: envía texto del iPhone al PC y recibe texto
  del PC (con historial local). Manual porque iOS no deja sincronizar
  el portapapeles solo en segundo plano.
- **Interfaz estilo NectarLink**: tarjetas, acento miel, temas claro,
  oscuro y automático.

## Lo que NO puede hacer en iPhone (y por qué)

iOS no le da a ninguna app de terceros los permisos que NectarLink usa
en Android. Ni esta app ni ninguna otra puede, en iPhone:

- ver ni responder notificaciones de otras apps,
- leer ni enviar SMS o WhatsApp,
- ver ni contestar llamadas,
- mostrar la pantalla del iPhone en el PC,
- sincronizar el portapapeles sola en segundo plano.

La app lo explica también en su pantalla de Ajustes, para que nadie
espere esas funciones.

---

## Requisitos

- **En el PC**: el programa `pc-iphone-transfer.exe` (Rust) corriendo
  en la misma Wi-Fi que el iPhone, con sus carpetas `Compartidos` y
  `Recibidos`. Está en `~/workspace/pc-iphone-transfer/`.
- **En el iPhone**: iOS 16 o posterior.
- **Para compilar**: no hace falta un Mac propio; la compilación se
  hace en GitHub Actions (ver abajo).

---

## 1. Crear el repositorio y subir el código

El repositorio **aún no existe**; cuando el usuario lo confirme, se
crea en GitHub (por ejemplo `Warriomr988/nectarlink-iphone`) y se sube
el código así, desde la carpeta del proyecto:

```bash
cd ~/workspace/nectarlink-iphone
git init
git add .
git commit -m "NectarLink para iPhone v1.0"
git branch -M main
git remote add origin https://github.com/Warriomr988/nectarlink-iphone.git
git push -u origin main
```

(La carpeta `~/workspace/.swift-check/` con el toolchain de Swift para
Linux NO forma parte del proyecto y no debe subirse: es solo una
herramienta de verificación local.)

## 2. Cómo se compila el .ipa (GitHub Actions)

El workflow `.github/workflows/ios.yml` corre solo al subir código a
`main` (o a mano desde la pestaña Actions):

1. Usa un runner `macos-15` y elige **Xcode 16.4** (fijado en el
   workflow; se subió de 16.2 a 16.4 el 06/12/2026 porque la 16.2 dejó
   de coincidir con los runtimes del simulador del runner y el
   compilador del catálogo de recursos fallaba con «No simulator
   runtime version ... available to use with iphonesimulator SDK
   version», que no era un error del código) y descarga la plataforma
   iOS antes de archivar (`sudo xcodebuild -downloadPlatform iOS`).
2. Compila y archiva el proyecto **sin firmar**
   (`CODE_SIGNING_ALLOWED=NO`), porque no hay certificado.
3. Empaqueta el `.app` en un **`NectarLinkIOS.ipa` sin firmar**.
4. Lo sube como artefacto **`NectarLinkIOS-ipa`** del workflow.

Para bajarlo: GitHub → repositorio → pestaña **Actions** → la corrida
→ artefactos → `NectarLinkIOS-ipa` (un zip con el `.ipa` dentro).

## 3. Instalar el .ipa en el iPhone

### Opción A: AltStore (gratis, con cuenta de Apple normal)

1. En el PC con Windows, instala **AltServer** desde
   [altstore.io](https://altstore.io) y ábrelo.
2. En el iPhone, instala **AltStore** desde el mismo sitio (se instala
   a través de AltServer por Wi-Fi o por cable).
3. Copia el `.ipa` al iPhone (por ejemplo con el propio programa de
   transferencia) y ábrelo con AltStore, o usa «Mis apps → +» en
   AltStore y elige el `.ipa`.
4. AltStore lo firma con tu Apple ID **gratuito**. Esa firma dura
   **7 días**: AltStore la renueva solo mientras el iPhone y el PC
   estén en la misma Wi-Fi (si no, hay que abrir AltStore y pulsar
   «Refresh»). Con cuenta gratuita se pueden tener hasta **3 apps**
   instaladas así a la vez.
5. La primera vez, el iPhone pedirá confiar en el desarrollador:
   Ajustes → General → VPN y gestión de dispositivos → tu Apple ID →
   Confiar.

### Opción B: cuenta de desarrollador de pago (99 USD/año)

Con la membresía del Apple Developer Program se puede firmar la app
por un año y distribuirla por **TestFlight** (hasta 10.000 probadores)
o por la App Store. Para eso habría que firmar el archivo en Xcode
con el equipo de desarrollo (cambiar `CODE_SIGN_STYLE` y el equipo en
el proyecto) en vez de usar el `.ipa` sin firmar de Actions.

---

## 4. Emparejar la app con el PC

1. Abre `pc-iphone-transfer.exe` en el PC (misma Wi-Fi que el iPhone).
2. Abre la app en el iPhone → pestaña **Inicio** → **Buscar de nuevo**.
   El PC aparece como «PC-iPhone». Tócalo para conectar.
3. Si no aparece, toca «Escribir la dirección a mano» y pon la IP y el
   puerto que muestra la ventana del PC (casi siempre 8080).
4. Acepta el permiso de **red local** la primera vez que iOS lo pida;
   sin ese permiso la app no puede ver el PC.

---

## Endpoints del servidor que usa la app

La app habla con el servidor Rust tal cual existe hoy:

| Método | Ruta | Para qué |
| ------ | ---- | -------- |
| GET | `/api/archivos` | Lista de `Compartidos`: `[{nombre, tamano, modificado}]` |
| GET | `/descargar/{nombre}` | Descarga, con `Range` y `206` para reanudar |
| POST | `/subir` | Subida multipart, campo `archivos`, responde `{guardados, errores}` |
| GET | `/qr.svg` | QR de la dirección del PC |

## Cambios propuestos al servidor (pequeños, sin tocar lo que funciona)

La pantalla de Portapapeles necesita un endpoint que el servidor aún
no tiene. La app ya lo llama y, si el PC responde 404, avisa claro
que esa versión del servidor no lo tiene. Para activarlo, basta añadir
al `main.rs` del servidor, guardando el último texto en memoria:

```rust
// GET  /api/portapapeles -> {"texto": "..."} (o {"texto": ""} si no hay nada)
// POST /api/portapapeles -> recibe {"texto": "..."} y lo guarda
```

Y, como mejora opcional, un `GET /api/recibidos` igual que
`/api/archivos` pero sobre la carpeta `Recibidos`, para que la app
pueda mostrar lo que ya se subió al PC. **No se ha modificado el
servidor**: el programa del PC sigue funcionando tal cual está.

---

## Solución de problemas

- **La app no encuentra el PC**: revisa que el `.exe` esté abierto en
  el PC y que ambos estén en la **misma Wi-Fi**. Algunos routers o la
  red de invitados bloquean el multicast (mDNS): usa la conexión
  manual con la IP que muestra la ventana del PC.
- **iOS no pidió el permiso de red local**: Ajustes → NectarLink →
  Red local, y actívalo. Sin ese permiso no hay descubrimiento.
- **Una descarga se cortó**: vuelve a pulsar Descargar; la app pide
  solo lo que falta con `Range` en vez de empezar de cero.
- **El portapapeles dice que el servidor no lo tiene**: es el 404 del
  endpoint propuesto; aplica el cambio de arriba al servidor y
  recompílalo, o copia el texto a mano.
- **El .ipa no se instala con AltStore**: revisa que AltServer esté
  abierto en el PC y que el iPhone confíe en tu Apple ID (Ajustes →
  General → VPN y gestión de dispositivos). Con cuenta gratuita, el
  límite es de 3 apps instaladas así.
- **Actions falla al compilar**: abre la corrida en la pestaña Actions
  y mira el paso que falló; lo más habitual es que el runner ya no
  tenga Xcode 16.4 (el workflow cae al Xcode por defecto si no lo
  encuentra, y lo muestra en el log).

---

## Estado de verificación (honesto)

Verificado en esta máquina Linux (sin Mac y sin iPhone real):

- **Sintaxis y tipos** de `Models.swift` y de `PCClient.swift`
  (cliente HTTP: listado, descarga con reanudación, subida multipart,
  portapapeles) con el toolchain **Swift 6.1.2 para Linux**: pasan sin
  errores (solo 2 avisos menores, uno propio del modo Swift 6 que no
  aplica porque el proyecto usa Swift 5). La comprobación usó un shim
  con `ObservableObject`/`@Published` y `FoundationNetworking`, porque
  Combine y URLSession no existen en Linux tal cual.
- `BonjourDiscovery.swift` **no** se pudo comprobar aquí: `NetService`
  no existe en el Foundation de Linux (sí existe en iOS, donde va a
  correr). Su lógica es la estándar de `NetServiceBrowser` + resolución
  con `getnameinfo`.
- Las vistas SwiftUI, `PhotoBackup` (Photos/AVFoundation) y
  `ClipboardStore` (UIKit) **no** se pueden compilar en Linux: dependen
  del SDK de iOS. Se revisaron a mano con cuidado.
- El workflow `.github/workflows/ios.yml` es YAML válido y usa
  acciones con versión fijada (`actions/checkout@v4`,
  `actions/upload-artifact@v4`).
- El `project.pbxproj` se revisó con un script: todos los IDs
  referenciados existen, los 12 archivos Swift están en la fase de
  compilación y el esquema compartido apunta al target correcto.
- El icono es un marcador temporal (fondo miel con dos anillos):
  válido como `AppIcon`, pero conviene reemplazarlo por un icono
  diseñado antes de publicar.

**Corrección del 06/12/2026 (tras el primer fallo en Actions):** la
compilación falló con 4 errores: `DescubrimientoPC` no estaba en el
ámbito porque el `project.pbxproj` traía el identificador de
`BonjourDiscovery.swift` recortado en la fase Sources (le faltaban tres
ceros), así que el archivo no se compilaba; y `PHAsset.fetchAssets`
usaba `.any`, que no existe en `PHAssetMediaType`, corregido a
`fetchAssets(with: nil)`. Ambos arreglos están aplicados y el proyecto
se volvió a verificar (44 identificadores definidos y referenciados,
ninguno sin definir).

**Pendiente de verificar en el runner de macOS**: la compilación real
con Xcode 16.4 (el workflow la hace al subir el código), la
instalación del `.ipa` con AltStore y el uso real en el iPhone con el
PC (descubrimiento mDNS de punta a punta, descarga, subida y respaldo
de fotos).
