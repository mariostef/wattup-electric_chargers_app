import '../../app/config.dart';
import '../api/api_client.dart';
import 'api_stations_repository.dart';
import 'mock_stations_repository.dart';
import 'stations_repository.dart';

StationsRepository buildStationsRepository() {
  switch (AppConfig.dataMode) {
    case DataMode.mock:
      return MockStationsRepository();
    case DataMode.real:
      return ApiStationsRepository(ApiClient(baseUrl: AppConfig.apiBaseUrl));
  }
}
