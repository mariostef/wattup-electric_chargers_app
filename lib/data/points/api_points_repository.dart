import '../api/api_client.dart';
import 'charging_point.dart';
import 'points_repository.dart';

class ApiPointsRepository implements PointsRepository {
  final ApiClient client;

  ApiPointsRepository(this.client);

  @override
  Future<List<ChargingPoint>> fetchPoints() async {
    final res = await client.dio.get('/api/points');

    final data = res.data;
  

    return data.map((e) {
      final m = e as Map<String, dynamic>;
      return ChargingPoint(
        providerName: (m['providerName'] ?? '').toString(),
        pointId: (m['pointid'] ?? '').toString(),
        lon: double.parse(m['lon'].toString()),
        lat: double.parse(m['lat'].toString()),
        status: (m['status'] ?? '').toString(),
        cap: int.parse(m['cap'].toString()),
      );
    }).toList();
  }
}
