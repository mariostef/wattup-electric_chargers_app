import '../api/api_client.dart';
import 'charging_point.dart';
import 'points_repository.dart';

class ApiPointsRepository implements PointsRepository {
  final ApiClient client;

  ApiPointsRepository(this.client);

  @override
  Future<List<ChargingPoint>> fetchPoints({String? status, int? userId}) async {
    final res = await client.dio.get(
      '/api/points',
      queryParameters: {
        if (status != null) 'status': status,
        if (userId != null) 'user_id': userId,
      },
    );

    final data = res.data;
    if (data is! List) return [];

    return data.map<ChargingPoint>((e) {
      final m = e as Map<String, dynamic>;
      return ChargingPoint(
        providerName: (m['providerName'] ?? '').toString(),
        pointId: (m['pointid'] ?? '').toString(),
        lon: double.parse(m['lon'].toString()),
        lat: double.parse(m['lat'].toString()),
        status: (m['status'] ?? '').toString(),
        cap: int.parse(m['cap'].toString()),
        stationId: m['stationId']?.toString(),
        stationName: m['stationName']?.toString(),
        stationAddress: m['stationAddress']?.toString(),
        kwhPrice: m['kwhPrice'] == null
            ? null
            : double.tryParse(m['kwhPrice'].toString()),
        reservationEndTime: m['reservationEndTime']?.toString(),
        nextBookingStart: m['nextBookingStart']?.toString(),
        nextBookingEnd: m['nextBookingEnd']?.toString(),
        myActiveBooking: (m['myActiveBooking'] == true),
        myBookingId: m['myBookingId'] == null
            ? null
            : int.tryParse(m['myBookingId'].toString()),
        myBookingEnd: m['myBookingEnd']?.toString(),
      );
    }).toList();
  }
}
