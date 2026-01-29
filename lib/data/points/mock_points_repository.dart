import 'dart:async';
import 'charging_point.dart';
import 'points_repository.dart';

class MockPointsRepository implements PointsRepository {
  @override
  Future<List<ChargingPoint>> fetchPoints() async {
    await Future.delayed(const Duration(milliseconds: 300));

    return const [
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1000',
        lon: 23.481500,
        lat: 40.224085,
        status: 'available',
        cap: 50,
      ),
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1001',
        lon: 21.786906,
        lat: 38.719888,
        status: 'offline',
        cap: 22,
      ),
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1002',
        lon: 23.481500,
        lat: 40.224085,
        status: 'available',
        cap: 150,
      ),
    ];
  }
}
