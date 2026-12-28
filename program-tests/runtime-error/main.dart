import 'maze.dart';

int firstStep(List<int> steps) {
  return steps[5];
}

void main() {
  move();
  print(firstStep([1, 2]));
}
