import 'transactions_repository.dart';
import 'tx.dart';

class MockTransactionsRepository implements TransactionsRepository {
  @override
  Future<List<Tx>> fetchTransactions({
    required int userId,
    DateTime? from,
    DateTime? to,
  }) async {
    final all = [..._demoDec2025, ..._demoJan2026];
    if (from == null || to == null) return all;
    return all
        .where((t) => !t.date.isBefore(from) && !t.date.isAfter(to))
        .toList();
  }
}

final _demoJan2026 = <Tx>[
  Tx(
    kind: TxKind.charge,
    status: TxStatus.success,
    date: DateTime(2026, 1, 6, 20, 0),
    title: 'Charge — CHG-1008',
    subtitle: '8.5 kWh • Visa **** 1284',
    amountEur: '€3.40',
    stationName: 'Wattup Station — Syntagma',
    totalKwh: 8.5,
    costEur: 3.40,
        durationMinutes: 24,
        durationSeconds: 24 * 60,
    energySeries: [0.10, 0.18, 0.26, 0.40, 0.52, 0.63, 0.72, 0.80, 0.86],
  ),
  Tx(
    kind: TxKind.refund,
    status: TxStatus.success,
    date: DateTime(2026, 1, 3, 10, 15),
    title: 'Refund — CHG-1006',
    subtitle: 'Cancelled session • Visa **** 1284',
    amountEur: '+€2.10',
    stationName: 'Wattup Station — Marousi',
    totalKwh: 0.0,
    costEur: 2.10,
        durationMinutes: 0,
        durationSeconds: 0,
    energySeries: const [],
  ),
  Tx(
    kind: TxKind.charge,
    status: TxStatus.pending,
    date: DateTime(2026, 1, 2, 18, 40),
    title: 'Charge — CHG-1001',
    subtitle: '12.2 kWh • Mastercard **** 7741',
    amountEur: '€5.49',
    stationName: 'Wattup Station — Piraeus',
    totalKwh: 12.2,
    costEur: 5.49,
        durationMinutes: 36,
        durationSeconds: 36 * 60,
    energySeries: [0.08, 0.14, 0.20, 0.32, 0.44, 0.55, 0.66, 0.74, 0.82, 0.88],
  ),
];

final _demoDec2025 = <Tx>[
  Tx(
    kind: TxKind.charge,
    status: TxStatus.success,
    date: DateTime(2025, 12, 20, 21, 7),
    title: 'Charge — CHG-1009',
    subtitle: '20.7 kWh • Visa **** 1284',
    amountEur: '€7.91',
    stationName: 'Wattup Station — Syntagma',
    totalKwh: 20.7,
    costEur: 7.91,
        durationMinutes: 58,
        durationSeconds: 58 * 60,
    energySeries: [
      0.05,
      0.10,
      0.16,
      0.22,
      0.30,
      0.38,
      0.47,
      0.57,
      0.66,
      0.75,
      0.83,
      0.90,
    ],
  ),
  Tx(
    kind: TxKind.charge,
    status: TxStatus.failed,
    date: DateTime(2025, 12, 18, 5, 7),
    title: 'Charge — CHG-1003',
    subtitle: '14.8 kWh • Apple Pay',
    amountEur: '€3.99',
    stationName: 'Wattup Station — Marousi',
    totalKwh: 14.8,
    costEur: 3.99,
        durationMinutes: 41,
        durationSeconds: 41 * 60,
    energySeries: [0.08, 0.16, 0.26, 0.38, 0.52, 0.61, 0.68],
  ),
];
