import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:true_size_print/src/incoming_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(IncomingFiles.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Sends a call from the "native" side to Dart.
  Future<void> nativeCalls(String method, Object? args) async {
    final completer = messenger.handlePlatformMessage(
      IncomingFiles.channelName,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );
    await completer;
  }

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('incoming_test'));
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  test('tells the native side it is ready', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    await IncomingFiles(onFile: (_, _) async {}).start();
    expect(calls, ['ready']);
  });

  test('works without a native side', () async {
    // No mock handler: invokeMethod throws MissingPluginException.
    await IncomingFiles(onFile: (_, _) async {}).start();
  });

  test('reads, then deletes, each file the native side opens', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    final file = File('${dir.path}/shared.pdf')
      ..writeAsBytesSync([0x25, 0x50, 0x44, 0x46]);
    final received = <(String, Uint8List)>[];
    await IncomingFiles(
      onFile: (name, bytes) async => received.add((name, bytes)),
    ).start();

    await nativeCalls('open', {'name': 'Receipt.pdf', 'path': file.path});

    expect(received, hasLength(1));
    expect(received.single.$1, 'Receipt.pdf');
    expect(received.single.$2, [0x25, 0x50, 0x44, 0x46]);
    expect(file.existsSync(), isFalse);
  });

  test('falls back to the file name and reports unreadable files', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    final names = <String>[];
    final errors = <String>[];
    await IncomingFiles(
      onFile: (name, _) async => names.add(name),
      onError: errors.add,
    ).start();

    final file = File('${dir.path}/photo.png')..writeAsBytesSync([1, 2, 3]);
    await nativeCalls('open', {'path': file.path});
    await nativeCalls('open', {'name': 'gone.png', 'path': '${dir.path}/x'});

    await nativeCalls('error', {'message': 'Could not open "x.pdf"'});

    expect(names, ['photo.png']);
    expect(errors, hasLength(2));
    expect(errors.first, contains('gone.png'));
    expect(errors.last, 'Could not open "x.pdf"');
  });
}
