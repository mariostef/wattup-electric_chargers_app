import '../../app/config.dart';
import '../api/api_client.dart';
import 'api_transactions_repository.dart';
import 'mock_transactions_repository.dart';
import 'transactions_repository.dart';

TransactionsRepository buildTransactionsRepository() {
  switch (AppConfig.dataMode) {
    case DataMode.mock:
      return MockTransactionsRepository();
    case DataMode.real:
      return ApiTransactionsRepository(ApiClient(baseUrl: AppConfig.apiBaseUrl));
  }
}
