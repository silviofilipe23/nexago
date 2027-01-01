/// Mola andada quadro a quadro, para o que a mão pode mudar no meio do caminho.
class CredentialSpring {
  CredentialSpring({required this.stiffness, required this.damping});

  final double stiffness;
  final double damping;
  double value = 0;
  double velocity = 0;
  double target = 0;
  double _goal = 0;

  bool get isResting =>
      velocity.abs() < 0.02 && (_goal - value).abs() < 0.005;

  void step(double h, double goal) {
    _goal = goal;
    velocity += ((goal - value) * stiffness - velocity * damping) * h;
    value += velocity * h;
  }

  void jumpTo(double goal) {
    _goal = goal;
    value = goal;
    velocity = 0;
  }
}
