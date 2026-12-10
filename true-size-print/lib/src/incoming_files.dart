import 'dart:io';

import 'package:flutter/services.dart';

/// Called with each file another app hands to this one.
typedef IncomingFileHandler = Future<void> Function(
    String name, Uint8List bytes);

/// Receives files shared or printed to the app from other apps.
///
/// The native side (Android `MainActivity`, iOS `SceneDelegate`) copies each
/// incoming file (a share, an "Open with…", or a job sent to the
/// True Size Print virtual printer on Android) into the app's own storage and
/// calls `open` on [channelName] with `{name, path}` (or `error` with
/// `{message}` when it couldn't). Files that arrive before
/// Dart is listening are queued natively until [start] calls `ready`.
class IncomingFiles {
  IncomingFiles({
    required this.onFile,
    this.onError,
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'true_size_print/incoming';

  final IncomingFileHandler onFile;
  final void Function(String message)? onError;
  final MethodChannel _channel;

  /// Starts listening. Safe to call on platforms with no native side.
  Future<void> start() async {
    _channel.setMethodCallHandler(_handle);
    try {
      await _channel.invokeMethod<void>('ready');
    } on MissingPluginException {
      // Desktop and web: nothing is ever shared in.
    }
  }

  Future<void> _handle(MethodCall call) async {
    final args = Map<String, Object?>.from(call.arguments as Map);
    switch (call.method) {
      case 'open':
        return _open(args);
      case 'error':
        onError?.call(args['message'] as String);
      default:
        throw MissingPluginException('Unknown method ${call.method}');
    }
  }

  Future<void> _open(Map<String, Object?> args) async {
    final path = args['path'] as String;
    final name = (args['name'] as String?) ?? path.split('/').last;
    final file = File(path);
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException catch (e) {
      onError?.call('Could not read shared file "$name": ${e.message}');
      return;
    }
    // The native side made this copy for us; it isn't needed once read.
    try {
      await file.delete();
    } on FileSystemException {
      // Leftovers live in a cache folder the OS may clear.
    }
    await onFile(name, bytes);
  }
}
