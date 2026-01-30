class Connector {
  final String id;
  final String type;
  final int powerKw;
  final bool available;
  final String status;

  const Connector({
    required this.id,
    required this.type,
    required this.powerKw,
    required this.available,
    required this.status,
  });
}

class Station {
  final String id;
  final String name;
  final String address;
  final String? city;
  final double lat;
  final double lon;
  final String? operatorName;
  final bool status;
  final int available;
  final int total;
  final int maxKw;
  final double pricePerKwh;
  final List<Connector> connectors;
  final double? distanceKm;

  const Station({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.lat,
    required this.lon,
    required this.operatorName,
    required this.status,
    required this.available,
    required this.total,
    required this.maxKw,
    required this.pricePerKwh,
    required this.connectors,
    this.distanceKm,
  });
}
