// The functions that main.dart calls as it runs, once bin/trace_lines.dart has
// put the calls in. bin/build-program.sh copies this file next to the traced
// main.dart.
import 'dart:io';

const _lineLimit = 10000;
const _valueLimit = 100;

RandomAccessFile? _calls;
var _opened = false;
var _lines = 0;
var _lastLine = 0;
var _stopped = false;

String _escape(String text) =>
    text.replaceAll('\\', r'\\').replaceAll('\t', r'\t').replaceAll('\n', r'\n').replaceAll('\r', r'\r');

void _send(List<Object> fields) {
  if (!_opened) {
    _opened = true;
    final path = Platform.environment['INTEROP_CALLS'];
    // A pipe can't be opened to append, and writing to it adds to the end anyway.
    if (path != null) _calls = File(path).openSync(mode: FileMode.writeOnly);
  }
  _calls?.writeStringSync('${fields.join('\t')}\n');
}

void _start(int line, bool entering) {
  if (_stopped) return;
  _lines++;
  if (_lines > _lineLimit) {
    _stopped = true;
    _send(['@lines_stopped', line]);
  } else if (!entering || line != _lastLine) {
    _lastLine = line;
    _send(['@line_started', line]);
  }
}

String _text(Object? value) {
  final printed = value is String ? "'$value'" : '$value';
  return printed.length > _valueLimit ? printed.substring(0, _valueLimit) : printed;
}

/// Sends that a line is about to run.
void line(int line) => _start(line, false);

/// Sends that a function or a loop's body has started on its line, unless
/// that is already the last line sent, then each parameter's value. Every
/// call counts towards the limit, so a loop written on one line stops too.
void enter(int line, List<Object?> parameters) {
  _start(line, true);
  for (var i = 0; i + 1 < parameters.length; i += 2) {
    changed(line, parameters[i] as String, parameters[i + 1]);
  }
}

/// Sends that a line gave a variable this value.
void changed(int line, String name, Object? value) {
  if (_stopped || value is Function) return;
  _send(['@variable_changed', line, _escape(name), _escape(_text(value))]);
}
