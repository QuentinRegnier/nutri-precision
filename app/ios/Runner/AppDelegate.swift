import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        if let vaultRegistrar = self.registrar(forPlugin: "ICloudVaultPlugin") {
            ICloudVaultPlugin.register(with: vaultRegistrar)
        }
        if let hkRegistrar = self.registrar(forPlugin: "HealthKitBridgePlugin") {
            HealthKitBridgePlugin.register(with: hkRegistrar)
        }
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
}

