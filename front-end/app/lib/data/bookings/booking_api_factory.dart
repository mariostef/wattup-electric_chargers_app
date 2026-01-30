import '../../app/config.dart';
import '../api/api_client.dart';
import 'booking_api.dart';

BookingApi buildBookingApi() {
  return BookingApi(ApiClient(baseUrl: AppConfig.apiBaseUrl));
}
