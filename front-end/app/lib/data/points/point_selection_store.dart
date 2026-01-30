import 'package:flutter/foundation.dart';
import 'charging_point.dart';

class PointSelectionStore {
  static final ValueNotifier<ChargingPoint?> selected =
      ValueNotifier<ChargingPoint?>(null);

  static void select(ChargingPoint point) {
    selected.value = point;
  }

  static void clear() {
    selected.value = null;
  }
}
