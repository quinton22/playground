import Flutter
import Foundation

/// Hands files from other apps to Dart over `true_size_print/incoming`
/// (see lib/src/incoming_files.dart). Two ways in:
///
/// - "Open in True Size Print" / Copy to: iOS opens the app with a file URL
///   (the app declares image and PDF document types in Info.plist).
/// - The Share Extension saves the file in the shared App Group folder, then
///   opens `truesizeprint://shared`. The folder is also checked whenever the
///   app comes to the foreground, in case the extension couldn't open the app.
final class IncomingFiles {
  static let shared = IncomingFiles()

  /// Must match ShareExtension/ShareViewController.swift and both
  /// .entitlements files.
  static let appGroup = "group.dev.playground.trueSizePrint"
  static let urlScheme = "truesizeprint"
  static let sharedFolder = "Incoming"

  private var channel: FlutterMethodChannel?
  private var dartReady = false
  private var pending: [(method: String, args: [String: String])] = []

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "true_size_print/incoming", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, call.method == "ready" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.dartReady = true
      for item in self.pending {
        channel.invokeMethod(item.method, arguments: item.args)
      }
      self.pending.removeAll()
      result(nil)
    }
    self.channel = channel
  }

  /// Handles a URL the app was opened with.
  func handle(_ url: URL) {
    if url.isFileURL {
      importFile(at: url)
    } else if url.scheme == Self.urlScheme {
      collectShared()
    }
  }

  /// Opens the newest file the Share Extension left, and clears the folder.
  func collectShared() {
    let fm = FileManager.default
    guard
      let container = fm.containerURL(
        forSecurityApplicationGroupIdentifier: Self.appGroup)
    else { return }
    let folder = container.appendingPathComponent(Self.sharedFolder, isDirectory: true)
    // Each share is a subfolder holding one file with its original name.
    guard
      let shares = try? fm.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: [.creationDateKey]),
      !shares.isEmpty
    else { return }
    let newest = shares.max { creationDate($0) < creationDate($1) }!
    if let file = try? fm.contentsOfDirectory(at: newest, includingPropertiesForKeys: nil).first
    {
      importFile(at: file)
    }
    for share in shares { try? fm.removeItem(at: share) }
  }

  private func creationDate(_ url: URL) -> Date {
    (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
  }

  /// Moves (or copies) the file into tmp/, where Dart reads and deletes it.
  private func importFile(at url: URL) {
    let fm = FileManager.default
    let name = url.lastPathComponent
    let dir = fm.temporaryDirectory.appendingPathComponent("incoming", isDirectory: true)
    let target = dir.appendingPathComponent(UUID().uuidString + "-" + name)
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    do {
      try fm.createDirectory(at: dir, withIntermediateDirectories: true)
      do {
        // Files in our own Inbox or App Group folder can simply be moved.
        try fm.moveItem(at: url, to: target)
      } catch {
        try fm.copyItem(at: url, to: target)
      }
      send("open", ["name": name, "path": target.path])
    } catch {
      send("error", ["message": "Could not open \"\(name)\": \(error.localizedDescription)"])
    }
  }

  private func send(_ method: String, _ args: [String: String]) {
    if dartReady, let channel {
      channel.invokeMethod(method, arguments: args)
    } else {
      pending.append((method, args))
    }
  }
}
