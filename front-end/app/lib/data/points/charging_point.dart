class ChargingPoint {
  final String providerName;
  final String pointId;
  final double lon;
  final double lat;
  final String status; // available/offline/malfunction
  final int cap; // kW

  const ChargingPoint({
    required this.providerName,
    required this.pointId,
    required this.lon,
    required this.lat,
    required this.status,
    required this.cap,
  });

  bool get isAvailable => status.toLowerCase() == 'available';
}
