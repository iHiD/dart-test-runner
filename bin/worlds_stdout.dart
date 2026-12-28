// Runs the program's main so that each print reaches the calls pipe as
// @stdout_written, with the line of main.dart that printed it. A zone catches
// print, and IOOverrides puts its own stdout in place for stdout.write.
// bin/build-program.sh copies this file into the program's folder, as
// worlds_stdout.dart, and compiles worlds_main.dart, which calls run.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

final _calls = () {
  final path = Platform.environment['INTEROP_CALLS'];
  // A pipe can't be opened to append, and writing to it adds to the end anyway.
  return path == null ? null : File(path).openSync(mode: FileMode.writeOnly);
}();

String _escape(String text) =>
    text.replaceAll('\\', r'\\').replaceAll('\t', r'\t').replaceAll('\n', r'\n').replaceAll('\r', r'\r');

// The innermost frame in main.dart, so a print inside a function names the
// line in the function, and one from another file names the line in main.dart
// that led there.
String _line() => RegExp(r'/main\.dart:(\d+)').firstMatch(StackTrace.current.toString())?.group(1) ?? '';

void _send(String text) {
  if (text.isEmpty) return;
  _calls!.writeStringSync('@stdout_written\t${_line()}\t${_escape(text)}\n');
}

class _Stdout implements Stdout {
  _Stdout(this._real);
  final Stdout _real;

  @override
  Encoding encoding = utf8;
  @override
  String lineTerminator = '\n';

  @override
  void write(Object? object) => _send('$object');
  @override
  void writeln([Object? object = '']) => _send('$object\n');
  @override
  void writeAll(Iterable objects, [String separator = '']) => _send(objects.join(separator));
  @override
  void writeCharCode(int charCode) => _send(String.fromCharCode(charCode));
  @override
  void add(List<int> data) => _send(utf8.decode(data, allowMalformed: true));

  @override
  void addError(Object error, [StackTrace? stackTrace]) => _real.addError(error, stackTrace);
  @override
  Future addStream(Stream<List<int>> stream) => stream.forEach(add);
  @override
  Future close() => _real.close();
  @override
  Future get done => _real.done;
  @override
  Future flush() => _real.flush();
  @override
  bool get hasTerminal => false;
  @override
  IOSink get nonBlocking => this;
  @override
  bool get supportsAnsiEscapes => false;
  @override
  int get terminalColumns => _real.terminalColumns;
  @override
  int get terminalLines => _real.terminalLines;
}

void run(Function main) {
  void start() => main is void Function(List<String>) ? main(<String>[]) : main();
  if (_calls == null) return start();
  final replacement = _Stdout(stdout);
  IOOverrides.runZoned(
    () => runZoned(start, zoneSpecification: ZoneSpecification(print: (_, _, _, line) => _send('$line\n'))),
    stdout: () => replacement,
  );
}
