enum ConfidenceLevel {
  high(1.0),
  medium(0.7),
  low(0.4),
  uncertain(0.1);

  final double value;
  const ConfidenceLevel(this.value);
}
