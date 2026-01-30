import '../../app/config.dart';
import '../api/api_client.dart';
import 'charging_api.dart';

ChargingApi buildChargingApi() {
  return ChargingApi(ApiClient(baseUrl: AppConfig.apiBaseUrl));
}
