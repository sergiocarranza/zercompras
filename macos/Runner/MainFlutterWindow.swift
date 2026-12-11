import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Tamaño al abrir: 600 de ancho × 750 de alto (puntos de pantalla), centrada. Se puede agrandar o achicar.
    self.setContentSize(NSSize(width: 600, height: 750))
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()

    // Título de la ventana: «ZerShopping - v…» (la versión sale de pubspec.yaml)
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    self.title = "ZerShopping - v\(version)"
  }
}
