import '../../app/config.dart';
import '../api/api_client.dart';
import 'api_points_repository.dart';
import 'mock_points_repository.dart';
import 'points_repository.dart';

PointsRepository buildPointsRepository() {
  switch (AppConfig.dataMode) {
    case DataMode.mock:
      return MockPointsRepository();
    case DataMode.real:
      return ApiPointsRepository(ApiClient(baseUrl: AppConfig.apiBaseUrl));
  }
}
