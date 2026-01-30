import '../api/api_client.dart';
import 'station.dart';
import 'stations_repository.dart';

class ApiStationsRepository implements StationsRepository {
  final ApiClient client;

  ApiStationsRepository(this.client);

  @override
  Future<List<Station>> fetchStations() async {
    final res = await client.dio.get('/api/stations');
    final data = res.data;

    if (data is! List) {
      return [];
    }

    return data.map<Station>((e) => _fromMap(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<Station> fetchStation(String id) async {
    final res = await client.dio.get('/api/station/$id');
    final data = res.data as Map<String, dynamic>;
    return _fromMap(data);
  }

  Station _fromMap(Map<String, dynamic> m) {
    final chargers = (m['chargers'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(
          (c) => Connector(
            id: (c['id'] ?? '').toString(),
            type: (c['type'] ?? '').toString(),
            powerKw: int.parse((c['powerKw'] ?? 0).toString()),
            available: (c['available'] ?? false) == true,
            status: (c['status'] ?? '').toString(),
          ),
        )
        .toList();

    return Station(
      id: (m['stationId'] ?? '').toString(),
      name: (m['name'] ?? '').toString(),
      address: (m['address'] ?? '').toString(),
      city: (m['city'] ?? '').toString(),
      lat: double.parse((m['lat'] ?? 0).toString()),
      lon: double.parse((m['lon'] ?? 0).toString()),
      operatorName: (m['operatorName'] ?? '').toString(),
      status: (m['status'] ?? false) == true,
      available: int.parse((m['available'] ?? 0).toString()),
      total: int.parse((m['total'] ?? 0).toString()),
      maxKw: int.parse((m['maxKw'] ?? 0).toString()),
      pricePerKwh: double.parse((m['pricePerKwh'] ?? 0).toString()),
      connectors: chargers,
    );
  }
}
