enum TxKind { charge, refund }

enum TxStatus { success, pending, failed }

class Tx {
  final TxKind kind;
  final TxStatus status;
  final DateTime date;
  final String title;
  final String subtitle;
  final String amountEur;

  final String? stationName;
  final double totalKwh;
  final double costEur;
  final int durationMinutes;
  final int durationSeconds;
  final List<double> energySeries;

  const Tx({
    required this.kind,
    required this.status,
    required this.date,
    required this.title,
    required this.subtitle,
    required this.amountEur,
    this.stationName,
    this.totalKwh = 0.0,
    this.costEur = 0.0,
    this.durationMinutes = 0,
    this.durationSeconds = 0,
    this.energySeries = const [],
  });

  String get statusLabel {
    switch (status) {
      case TxStatus.success:
        return 'Success';
      case TxStatus.pending:
        return 'Pending';
      case TxStatus.failed:
        return 'Failed';
    }
  }
}
