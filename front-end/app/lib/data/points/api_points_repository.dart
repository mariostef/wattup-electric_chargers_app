import '../api/api_client.dart';
import 'charging_point.dart';
import 'points_repository.dart';

class ApiPointsRepository implements PointsRepository {
  final ApiClient client;

  ApiPointsRepository(this.client);

  @override
  Future<List<ChargingPoint>> fetchPoints({String? status, int? userId}) async {
    final res = await client.dio.get(
      '/api/points_full',
      queryParameters: {
        if (status != null) 'status': status,
        if (userId != null) 'user_id': userId,
      },
    );

    final data = res.data;
    if (data is! List) return [];

    return data.map<ChargingPoint>((e) {
      final m = e as Map<String, dynamic>;
      final lon = double.tryParse(m['lon']?.toString() ?? '');
      final lat = double.tryParse(m['lat']?.toString() ?? '');
      final cap = int.tryParse(m['cap']?.toString() ?? '');
      return ChargingPoint(
        providerName: (m['providerName'] ?? '').toString(),
        pointId: (m['pointid'] ?? '').toString(),
        lon: lon ?? 0.0,
        lat: lat ?? 0.0,
        status: (m['status'] ?? '').toString(),
        cap: cap ?? 0,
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
        myBookingStart: m['myBookingStart']?.toString(),
        myBookingEnd: m['myBookingEnd']?.toString(),
      );
    }).toList();
  }
}
