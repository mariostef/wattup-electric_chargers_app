import 'tx.dart';

abstract class TransactionsRepository {
  Future<List<Tx>> fetchTransactions({
    required int userId,
    DateTime? from,
    DateTime? to,
  });
}
