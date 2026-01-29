import 'package:flutter/foundation.dart';
import '../../data/points/charging_point.dart';
import '../../data/points/points_repository.dart';

class MapController extends ChangeNotifier {
  final PointsRepository repo;

  MapController(this.repo);

  bool loading = false;
  String? error;
  List<ChargingPoint> points = [];

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      points = await repo.fetchPoints();
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
