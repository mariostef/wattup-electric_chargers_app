import 'station.dart';

abstract class StationsRepository {
  Future<List<Station>> fetchStations();
  Future<Station> fetchStation(String id);
}
