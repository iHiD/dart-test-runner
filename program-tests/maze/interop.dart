import 'dart:io';

class Interop {
  static final RandomAccessFile _calls =
      File(Platform.environment['INTEROP_CALLS']!).openSync(mode: FileMode.writeOnly);
  static final RandomAccessFile _replies =
      File(Platform.environment['INTEROP_REPLIES']!).openSync();
  static bool _started = false;

  static String exec(String name, [List<Object> args = const []]) {
    if (!_started) {
      _started = true;
      _send('program_started', 0, const []);
    }
    return _send(name, _studentLine(), args);
  }

  // The nearest frame in main.dart is the student's line that made the call.
  static int _studentLine() {
    final frame = RegExp(r'/main\.dart:(\d+)').firstMatch(StackTrace.current.toString());
    return frame == null ? 0 : int.parse(frame.group(1)!);
  }

  static String _send(String name, int line, List<Object> args) {
    _calls.writeStringSync('${[name, line, ...args].join('\t')}\n');

    // A pipe has to be read a byte at a time, so that nothing past the new line is taken.
    final bytes = <int>[];
    for (var byte = _replies.readByteSync(); byte != -1 && byte != 10; byte = _replies.readByteSync()) {
      bytes.add(byte);
    }
    final reply = String.fromCharCodes(bytes);
    final tab = reply.indexOf('\t');
    final status = tab == -1 ? reply : reply.substring(0, tab);
    if (status != 'ok') {
      exit(status == 'done' ? 0 : 1);
    }
    return tab == -1 ? '' : reply.substring(tab + 1);
  }
}
