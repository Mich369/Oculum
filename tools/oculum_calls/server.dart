// CLI entry point. Flutter provides bytes from its own asset bundle.
import 'dart:io';
import 'package:oculum/services/oculum_call_server.dart';

export 'package:oculum/services/oculum_call_server.dart' show CallServer;

Future<CallServer> startPreview() => CallServer.start(
  load: (name) async {
    final file = File.fromUri(Platform.script.resolve(name));
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    return file.readAsBytes();
  },
);

Future<void> main() async {
  final server = await startPreview();
  stdout.writeln(server.url);
}
