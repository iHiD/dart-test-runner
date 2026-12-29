import 'interop.dart';

void move() {
  Interop.exec('move');
}

void turnLeft() {
  Interop.exec('turn_left');
}

bool canMove() {
  return Interop.exec('can_move') == 'true';
}
