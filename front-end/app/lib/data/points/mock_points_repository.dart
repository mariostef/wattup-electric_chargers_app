import 'dart:async';
import 'charging_point.dart';
import 'points_repository.dart';

class MockPointsRepository implements PointsRepository {
  @override
  Future<List<ChargingPoint>> fetchPoints({String? status, int? userId}) async {
    await Future.delayed(const Duration(milliseconds: 300));

    final all = const [
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1000',
        lon: 23.481500,
        lat: 40.224085,
        status: 'available',
        cap: 50,
        stationId: '4',
        stationName: 'Station Αλεξανδρούπολη',
        stationAddress: 'Αποστόλων 8',
        kwhPrice: 0.17,
        nextBookingStart: '2026-01-30 10:00',
        nextBookingEnd: '2026-01-30 10:45',
        myActiveBooking: false,
      ),
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1001',
        lon: 21.786906,
        lat: 38.719888,
        status: 'offline',
        cap: 22,
        stationId: '3',
        stationName: 'Station Ηράκλειο',
        stationAddress: 'Σπόων 84',
        kwhPrice: 0.46,
        nextBookingStart: '2026-01-30 12:00',
        nextBookingEnd: '2026-01-30 13:00',
        myActiveBooking: false,
      ),
      ChargingPoint(
        providerName: 'bestPowerGR',
        pointId: 'CHG-1002',
        lon: 23.481500,
        lat: 40.224085,
        status: 'available',
        cap: 150,
        stationId: '4',
        stationName: 'Station Αλεξανδρούπολη',
        stationAddress: 'Αποστόλων 8',
        kwhPrice: 0.47,
        nextBookingStart: '',
        nextBookingEnd: '',
        myActiveBooking: false,
      ),
    ];
    if (status == null) return all;
    final statuses = status.split(',').map((s) => s.trim()).toSet();
    return all.where((p) => statuses.contains(p.status)).toList();
  }
}
