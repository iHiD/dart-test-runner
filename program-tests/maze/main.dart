import 'maze.dart';

void main() {
  move();
  turnLeft();
  if (canMove()) {
    move();
  }
  print('Finished');
}
