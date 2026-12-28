import 'dart:io';

import 'maze.dart';

void greet(String name) {
  stdout.write('Hello, ');
  print(name);
}

void main() {
  greet('maze');
  move();
  print('a\tb');
  stdout.writeln(42);
  for (final n in [1, 2]) stdout.write(n);
}
