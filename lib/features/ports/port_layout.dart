abstract final class PortLayout {
  static int columnCount(double width) => width < 600
      ? 1
      : width < 1100
      ? 2
      : 4;

  static double cardExtent(double width) => width < 600
      ? 278
      : width < 1100
      ? 266
      : 286;
}
