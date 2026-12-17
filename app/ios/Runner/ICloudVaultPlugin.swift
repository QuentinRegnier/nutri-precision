import Flutter
import UIKit
import UniformTypeIdentifiers

/// Pont natif iOS permettant de lire et écrire dans un dossier iCloud Drive choisi par
/// l'utilisateur via Fichiers (UIDocumentPickerViewController), sans entitlement iCloud payant.
/// Toutes les opérations utilisent NSFileCoordinator pour garantir l'atomicité et éviter les conflits.
final class ICloudVaultPlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
    private static let channelName = "com.nutriprecision/icloud_vault"
    private static let bookmarkKey = "nutriprecision_icloud_vault_bookmark"

    private var pendingPickResult: FlutterResult?

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = ICloudVaultPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "pickVaultDirectory":
            pickVaultDirectory(result: result)
        case "getVaultStatus":
            getVaultStatus(result: result)
        case "writeAtomicFile":
            guard let args = call.arguments as? [String: Any],
                  let relPath = args["relativePath"] as? String,
                  let content = args["content"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "relativePath et content requis", details: nil))
                return
            }
            writeAtomicFile(relativePath: relPath, content: content, result: result)
        case "appendLine":
            guard let args = call.arguments as? [String: Any],
                  let relPath = args["relativePath"] as? String,
                  let line = args["line"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "relativePath et line requis", details: nil))
                return
            }
            appendLine(relativePath: relPath, line: line, result: result)
        case "readAllFiles":
            guard let args = call.arguments as? [String: Any],
                  let relDir = args["relativeDir"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "relativeDir requis", details: nil))
                return
            }
            readAllFiles(relativeDir: relDir, result: result)
        case "readFile":
            guard let args = call.arguments as? [String: Any],
                  let relPath = args["relativePath"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "relativePath requis", details: nil))
                return
            }
            readFile(relativePath: relPath, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func pickVaultDirectory(result: @escaping FlutterResult) {
        guard let rootVC = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?.rootViewController else {
            result(FlutterError(code: "NO_VC", message: "Vue racine introuvable", details: nil))
            return
        }

        pendingPickResult = result
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        rootVC.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else {
            pendingPickResult?(nil)
            pendingPickResult = nil
            return
        }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }

        do {
            let bookmark = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
            pendingPickResult?(url.path)
        } catch {
            pendingPickResult?(FlutterError(code: "BOOKMARK_ERR", message: error.localizedDescription, details: nil))
        }
        pendingPickResult = nil
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        pendingPickResult?(nil)
        pendingPickResult = nil
    }

    private func resolveVaultURL() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: Self.bookmarkKey) else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return nil
        }
        if isStale {
            if let refreshed = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(refreshed, forKey: Self.bookmarkKey)
            }
        }
        return url
    }

    private func getVaultStatus(result: @escaping FlutterResult) {
        if let url = resolveVaultURL() {
            result(["configured": true, "path": url.lastPathComponent])
        } else {
            result(["configured": false, "path": ""])
        }
    }

    private func withScopedVault(_ work: (URL) throws -> Void, result: @escaping FlutterResult) {
        guard let rootURL = resolveVaultURL() else {
            result(FlutterError(code: "NO_VAULT", message: "Aucun dossier iCloud configuré", details: nil))
            return
        }
        let granted = rootURL.startAccessingSecurityScopedResource()
        defer { if granted { rootURL.stopAccessingSecurityScopedResource() } }
        do {
            try work(rootURL)
        } catch {
            result(FlutterError(code: "IO_ERR", message: error.localizedDescription, details: nil))
        }
    }

    private func writeAtomicFile(relativePath: String, content: String, result: @escaping FlutterResult) {
        withScopedVault({ rootURL in
            let fileURL = rootURL.appendingPathComponent(relativePath)
            let parentDir = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

            let coordinator = NSFileCoordinator()
            var coordErr: NSError?
            var writeErr: Error?
            coordinator.coordinate(writingItemAt: fileURL, options: .forReplacing, error: &coordErr) { targetURL in
                do {
                    try content.data(using: .utf8)?.write(to: targetURL, options: .atomic)
                } catch {
                    writeErr = error
                }
            }
            if let e = coordErr ?? writeErr { throw e }
            result(true)
        }, result: result)
    }

    private func appendLine(relativePath: String, line: String, result: @escaping FlutterResult) {
        withScopedVault({ rootURL in
            let fileURL = rootURL.appendingPathComponent(relativePath)
            let parentDir = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

            let coordinator = NSFileCoordinator()
            var coordErr: NSError?
            var ioErr: Error?
            coordinator.coordinate(writingItemAt: fileURL, options: .forMerging, error: &coordErr) { targetURL in
                do {
                    var existing = ""
                    if FileManager.default.fileExists(atPath: targetURL.path) {
                        existing = try String(contentsOf: targetURL, encoding: .utf8)
                    }
                    let updated = existing.isEmpty ? (line + "\n") : (existing.hasSuffix("\n") ? existing + line + "\n" : existing + "\n" + line + "\n")
                    try updated.data(using: .utf8)?.write(to: targetURL, options: .atomic)
                } catch {
                    ioErr = error
                }
            }
            if let e = coordErr ?? ioErr { throw e }
            result(true)
        }, result: result)
    }

    private func readFile(relativePath: String, result: @escaping FlutterResult) {
        withScopedVault({ rootURL in
            let fileURL = rootURL.appendingPathComponent(relativePath)
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                result(nil)
                return
            }
            let coordinator = NSFileCoordinator()
            var coordErr: NSError?
            var readErr: Error?
            var content: String?
            coordinator.coordinate(readingItemAt: fileURL, options: [], error: &coordErr) { targetURL in
                do {
                    content = try String(contentsOf: targetURL, encoding: .utf8)
                } catch {
                    readErr = error
                }
            }
            if let e = coordErr ?? readErr { throw e }
            result(content)
        }, result: result)
    }

    private func readAllFiles(relativeDir: String, result: @escaping FlutterResult) {
        withScopedVault({ rootURL in
            let dirURL = rootURL.appendingPathComponent(relativeDir)
            guard FileManager.default.fileExists(atPath: dirURL.path) else {
                result([String: String]())
                return
            }
            let items = try FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil)
            var out: [String: String] = [:]
            let coordinator = NSFileCoordinator()
            for item in items where !item.hasDirectoryPath {
                var coordErr: NSError?
                coordinator.coordinate(readingItemAt: item, options: [], error: &coordErr) { targetURL in
                    if let text = try? String(contentsOf: targetURL, encoding: .utf8) {
                        out[item.lastPathComponent] = text
                    }
                }
            }
            result(out)
        }, result: result)
    }
}
