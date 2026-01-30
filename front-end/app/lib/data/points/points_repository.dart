import 'charging_point.dart';

abstract class PointsRepository {
  Future<List<ChargingPoint>> fetchPoints({String? status, int? userId});
}
