import 'maze.dart';

int walk(int steps) {
  for (var i = 0; i < steps; i++) {
    move();
    move();
  }
  var moved = steps * 2;
  return moved;
}

void main() {
  var total = walk(1);
  var label = 'done\there';
  total += 2;
  if (canMove()) {
    turnLeft();
  }
  print('Finished');
}
