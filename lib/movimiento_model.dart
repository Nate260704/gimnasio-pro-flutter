class DatosMovimiento {
  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final bool aceleracionIncluyeGravedad;

  const DatosMovimiento({
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    this.aceleracionIncluyeGravedad = false,
  });
}
