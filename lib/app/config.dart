enum DataMode { mock, real }

class AppConfig {
  // Για τώρα mock για να χτίζετε UI χωρίς CORS.
  static const DataMode dataMode = DataMode.mock;

  // Όταν θα πάτε σε real backend:
  // 1) αλλάζετε dataMode σε DataMode.real
  // 2) βάζετε το σωστό URL (όχι 127.0.0.1 για όλους, εκτός αν όλοι τρέχουν local)
  static const String apiBaseUrl = 'http://127.0.0.1:9876';
}
