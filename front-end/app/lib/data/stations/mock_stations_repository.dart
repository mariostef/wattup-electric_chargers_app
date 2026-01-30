import '../mock_stations.dart';
import 'station.dart';
import 'stations_repository.dart';

class MockStationsRepository implements StationsRepository {
  @override
  Future<List<Station>> fetchStations() async {
    return demoStations;
  }

  @override
  Future<Station> fetchStation(String id) async {
    return demoStations.firstWhere((s) => s.id == id);
  }
}
