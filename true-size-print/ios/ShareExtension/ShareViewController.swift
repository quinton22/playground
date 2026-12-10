import UIKit
import UniformTypeIdentifiers

/// "True Size Print" in the share sheet.
///
/// Saves the shared image or PDF to the App Group folder the app reads
/// (Runner/IncomingFiles.swift), then opens the app.
class ShareViewController: UIViewController {
  /// Must match Runner/IncomingFiles.swift and both .entitlements files.
  private let appGroup = "group.dev.playground.trueSizePrint"
  private let sharedFolder = "Incoming"
  private let appURL = URL(string: "truesizeprint://shared")!

  private var started = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    let spinner = UIActivityIndicatorView(style: .large)
    spinner.translatesAutoresizingMaskIntoConstraints = false
    spinner.startAnimating()
    view.addSubview(spinner)
    NSLayoutConstraint.activate([
      spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !started else { return }
    started = true
    Task { @MainActor in
      do {
        try await saveSharedFile()
        if openApp() {
          extensionContext?.completeRequest(returningItems: nil)
        } else {
          finish(message: "Open True Size Print to continue. The file is waiting there.")
        }
      } catch {
        finish(message: error.localizedDescription, failed: true)
      }
    }
  }

  // MARK: Saving

  private struct ShareError: LocalizedError {
    let errorDescription: String?
  }

  private func saveSharedFile() async throws {
    let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
      .flatMap { $0.attachments ?? [] }
    guard
      let (provider, type) = providers.lazy.compactMap({ p -> (NSItemProvider, UTType)? in
        if p.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) { return (p, .pdf) }
        if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) { return (p, .image) }
        return nil
      }).first
    else { throw ShareError(errorDescription: "Share an image or a PDF.") }

    guard
      let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: appGroup)
    else { throw ShareError(errorDescription: "The App Group \(appGroup) is not set up.") }
    let folder = container
      .appendingPathComponent(sharedFolder, isDirectory: true)
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

    do {
      try await copyFileRepresentation(of: provider, type: type, into: folder)
    } catch {
      // Some apps (e.g. a screenshot being marked up) only offer an
      // in-memory image or data.
      try await copyItem(of: provider, type: type, into: folder)
    }
  }

  private func copyFileRepresentation(
    of provider: NSItemProvider, type: UTType, into folder: URL
  ) async throws {
    try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
      provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, error in
        // `url` is deleted when this handler returns, so copy it now.
        guard let url else {
          c.resume(throwing: error ?? ShareError(errorDescription: "Nothing to share."))
          return
        }
        do {
          let name = self.fileName(url.lastPathComponent, provider: provider, type: type)
          try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(name))
          c.resume()
        } catch {
          c.resume(throwing: error)
        }
      }
    }
  }

  private func copyItem(of provider: NSItemProvider, type: UTType, into folder: URL) async throws
  {
    let item = try await provider.loadItem(forTypeIdentifier: type.identifier, options: nil)
    let fallbackName = fileName(nil, provider: provider, type: type)
    switch item {
    case let url as URL:
      let name = fileName(url.lastPathComponent, provider: provider, type: type)
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(name))
    case let data as Data:
      try data.write(to: folder.appendingPathComponent(fallbackName))
    case let image as UIImage:
      guard let png = image.pngData() else {
        throw ShareError(errorDescription: "Could not read the image.")
      }
      let name = (fallbackName as NSString).deletingPathExtension + ".png"
      try png.write(to: folder.appendingPathComponent(name))
    default:
      throw ShareError(errorDescription: "Could not read the shared item.")
    }
  }

  /// A file name with an extension, so the app can tell what it is.
  nonisolated private func fileName(_ candidate: String?, provider: NSItemProvider, type: UTType) -> String {
    var name = candidate ?? provider.suggestedName ?? "Shared"
    if name.isEmpty { name = "Shared" }
    if (name as NSString).pathExtension.isEmpty {
      let ext = type == .pdf ? "pdf" : (type.preferredFilenameExtension ?? "img")
      name += "." + ext
    }
    return name.replacingOccurrences(of: "/", with: "_")
  }

  // MARK: Finishing

  /// Opens the containing app. Extensions can't call `UIApplication.open`
  /// directly, so find the application object in the responder chain.
  private func openApp() -> Bool {
    let selector = NSSelectorFromString("openURL:options:completionHandler:")
    var responder: UIResponder? = self
    while let current = responder {
      if current is UIApplication, current.responds(to: selector) {
        typealias OpenURL =
          @convention(c) (
            NSObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?
          ) -> Void
        let open = unsafeBitCast(current.method(for: selector), to: OpenURL.self)
        open(current, selector, appURL as NSURL, NSDictionary(), nil)
        return true
      }
      responder = current.next
    }
    return false
  }

  private func finish(message: String, failed: Bool = false) {
    let alert = UIAlertController(
      title: failed ? "Couldn't share" : "Saved", message: message, preferredStyle: .alert)
    alert.addAction(
      UIAlertAction(title: "OK", style: .default) { _ in
        if failed {
          self.extensionContext?.cancelRequest(
            withError: ShareError(errorDescription: message))
        } else {
          self.extensionContext?.completeRequest(returningItems: nil)
        }
      })
    present(alert, animated: true)
  }
}
