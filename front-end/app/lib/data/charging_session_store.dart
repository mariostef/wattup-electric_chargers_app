// lib/data/charging_session_store.dart

/// Απλό in-memory store για demo.
/// Κρατάει ποια sessions είναι active / paused ώστε να δείχνουμε Resume όταν χρειάζεται.
class ChargingSessionStore {
  // sessions που τρέχουν αυτή τη στιγμή
  static final Set<String> _activeStationIds = {};

  // sessions που έχουν γίνει pause (Stop)
  static final Set<String> _pausedStationIds = {};

  /// Ξεκινά ή συνεχίζει session για stationId
  static void start(String stationId) {
    _pausedStationIds.remove(stationId);
    _activeStationIds.add(stationId);
  }

  /// Κάνει pause session
  static void pause(String stationId) {
    if (_activeStationIds.contains(stationId)) {
      _activeStationIds.remove(stationId);
      _pausedStationIds.add(stationId);
    }
  }

  /// ✅ ΤΕΛΟΣ session (μετά από Finish/100% complete) -> καθαρίζουμε τα πάντα
  static void finish(String stationId) {
    _activeStationIds.remove(stationId);
    _pausedStationIds.remove(stationId);
  }

  /// Αν υπάρχει paused session για αυτό το station, μπορούμε να κάνουμε resume.
  static bool canResume(String stationId) {
    return _pausedStationIds.contains(stationId);
  }

  // (προαιρετικά) debug helpers
  static bool isActive(String stationId) =>
      _activeStationIds.contains(stationId);
  static bool isPaused(String stationId) =>
      _pausedStationIds.contains(stationId);
}
