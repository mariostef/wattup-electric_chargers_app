import '../api/api_client.dart';
import 'transactions_repository.dart';
import 'tx.dart';

class ApiTransactionsRepository implements TransactionsRepository {
  final ApiClient client;

  ApiTransactionsRepository(this.client);

  @override
  Future<List<Tx>> fetchTransactions({
    required int userId,
    DateTime? from,
    DateTime? to,
  }) async {
    final params = <String, dynamic>{
      'user_id': userId,
    };
    if (from != null && to != null) {
      params['from_s'] = _fmtDate(from);
      params['to_s'] = _fmtDate(to);
    }

    final res = await client.dio.get('/api/transactions', queryParameters: params);
    final data = res.data;
    if (data is! List) return [];

    return data.map<Tx>((e) {
      final m = e as Map<String, dynamic>;
      return Tx(
        kind: _parseKind(m['kind']),
        status: _parseStatus(m['status']),
        date: _parseDate(m['date']),
        title: (m['title'] ?? '').toString(),
        subtitle: (m['subtitle'] ?? '').toString(),
        amountEur: (m['amountEur'] ?? '').toString(),
        stationName: (m['stationName'] ?? '').toString(),
        totalKwh: double.tryParse((m['totalKwh'] ?? 0).toString()) ?? 0.0,
        costEur: double.tryParse((m['costEur'] ?? 0).toString()) ?? 0.0,
        durationMinutes: int.tryParse((m['durationMinutes'] ?? 0).toString()) ?? 0,
        durationSeconds: int.tryParse((m['durationSeconds'] ?? 0).toString()) ?? 0,
        energySeries: (m['energySeries'] is List)
            ? (m['energySeries'] as List).map((x) => double.tryParse(x.toString()) ?? 0).toList()
            : const [],
      );
    }).toList();
  }

  TxKind _parseKind(dynamic v) {
    final s = (v ?? '').toString().toLowerCase();
    return s == 'refund' ? TxKind.refund : TxKind.charge;
  }

  TxStatus _parseStatus(dynamic v) {
    final s = (v ?? '').toString().toLowerCase();
    switch (s) {
      case 'pending':
        return TxStatus.pending;
      case 'failed':
        return TxStatus.failed;
      default:
        return TxStatus.success;
    }
  }

  DateTime _parseDate(dynamic v) {
    var s = (v ?? '').toString();
    if (s.contains(' ') && !s.contains('T')) {
      s = s.replaceFirst(' ', 'T');
    }
    if (RegExp(r"\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$").hasMatch(s)) {
      s = '${s}:00';
    }
    try {
      return DateTime.parse(s);
    } catch (_) {
      return DateTime.now();
    }
  }

  String _fmtDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y$m$day';
  }
}
