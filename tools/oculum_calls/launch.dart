// Standalone Windows preview. Only the local browser connects to the server.
import 'dart:io';
import 'server.dart';

Future<void> main(List<String> args) async {
  final server = await CallServer.start();
  stdout.writeln(server.url);
  stdout.writeln('Oculum | Salotto locale');
  stdout.writeln('Apri lo stesso indirizzo in altre finestre su questo PC.');
  stdout.writeln('Usa solo nomi e contenuti di prova. Premi Invio per uscire.');
  if (Platform.isWindows && !args.contains('--no-open')) {
    try {
      final result = await Process.run('rundll32.exe', [
        'url.dll,FileProtocolHandler',
        server.url.toString(),
      ]);
      if (result.exitCode != 0) stdout.writeln('Apri il link indicato sopra.');
    } on ProcessException {
      stdout.writeln('Apri il link indicato sopra.');
    }
  }
  await stdin.first;
  await server.close();
}
