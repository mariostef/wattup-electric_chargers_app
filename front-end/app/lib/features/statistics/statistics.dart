// lib/features/statistics/statistics.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/transactions/transactions_repository.dart';
import '../../data/transactions/transactions_repository_factory.dart';
import '../../data/transactions/tx.dart';
import '../../shared/widgets/app_bottom_nav.dart';
import '../transaction_history/transaction_history.dart';

class StatisticsPage extends StatefulWidget {
  final TxFilter initialFilter;

  const StatisticsPage({super.key, required this.initialFilter});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  late TxFilter filter;
  late final TransactionsRepository _repo;
  List<Tx> _items = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    filter = widget.initialFilter;
    _repo = buildTransactionsRepository();
    _load();
  }

  Future<void> _openFilters() async {
    final updated = await showTxFilters(context, initial: filter);
    if (!mounted) return;
    if (updated != null) {
      setState(() => filter = updated);
      _load();
    }
  }

  List<Tx> get _tx {
    final filtered = List<Tx>.from(filter.apply(_items))
      ..sort((a, b) => a.date.compareTo(b.date));
    return filtered;
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _repo
        .fetchTransactions(
          userId: AppConfig.userId,
          from: filter.from,
          to: filter.to,
        )
        .then((list) {
          if (!mounted) return;
          setState(() {
            _items = list;
            _loading = false;
          });
        })
        .catchError((e) {
          if (!mounted) return;
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        });
  }

  // ------------------ parsing helpers (based on your demo data) ------------------

  double _parseAmountEur(String s) {
    // examples: "€3.40", "+€2.10"
    final cleaned = s.replaceAll('€', '').trim();
    return double.tryParse(cleaned) ?? 0.0;
  }

  double _parseKwhFromSubtitle(String subtitle) {
    // expected format: "8.5 kWh • Visa ...."
    final idx = subtitle.indexOf('kWh');
    if (idx <= 0) return 0.0;
    final left = subtitle.substring(0, idx).trim(); // "8.5"
    final parts = left.split(' ');
    final num = parts.isNotEmpty ? parts.first : left;
    return double.tryParse(num) ?? 0.0;
  }

  double get _totalKwh {
    final charges = _tx.where((t) => t.kind == TxKind.charge);
    return charges.fold<double>(
      0.0,
      (sum, t) => sum + _parseKwhFromSubtitle(t.subtitle),
    );
  }

  double get _totalCostEur {
    final charges = _tx.where((t) => t.kind == TxKind.charge);
    return charges.fold<double>(
      0.0,
      (sum, t) => sum + _parseAmountEur(t.amountEur),
    );
  }

  // ------------------ bucketing logic ------------------

  /// αποφασίζει πόσες μπάρες και τι "ανάλυση" θα έχει, ανάλογα με το filter range
  _BucketMode _bucketModeForFilter() {
    if (filter.from == null || filter.to == null) {
      // all time: monthly (καθαρό/λογικό default)
      return _BucketMode.monthly;
    }

    final days = (filter.to!.difference(filter.from!).inDays).abs() + 1;

    if (days <= 14) return _BucketMode.daily; // 2 εβδομάδες -> ανά ημέρα
    if (days <= 62) return _BucketMode.weekly; // ~2 μήνες -> ανά εβδομάδα
    if (days <= 400) return _BucketMode.monthly; // μέχρι ~1 χρόνο -> ανά μήνα
    return _BucketMode.yearly; // >1 χρόνο -> ανά έτος
  }

  List<_BarBucket> _buildBuckets() {
    final mode = _bucketModeForFilter();
    final charges = _tx.where((t) => t.kind == TxKind.charge).toList();

    final DateTime? from = filter.from;
    final DateTime? to = filter.to;

    // 1) build bucket map
    final map = <String, _BarBucket>{};

    for (final t in charges) {
      final key = _bucketKey(t.date, mode);
      final label = _bucketLabel(t.date, mode);

      map.putIfAbsent(
        key,
        () => _BarBucket(key: key, label: label, kwh: 0, cost: 0),
      );
      map[key] = map[key]!.copyWith(
        kwh: map[key]!.kwh + _parseKwhFromSubtitle(t.subtitle),
        cost: map[key]!.cost + _parseAmountEur(t.amountEur),
      );
    }

    var buckets = map.values.toList()..sort((a, b) => a.key.compareTo(b.key));

    // 2) fill missing buckets for cleaner timeline
    if (from != null && to != null) {
      buckets = _fillMissingBuckets(buckets, from, to, mode);
    }

    // 3) clamp max bars
    final maxBars = switch (mode) {
      _BucketMode.daily => 14,
      _BucketMode.weekly => 10,
      _BucketMode.monthly => 12,
      _BucketMode.yearly => 8,
    };

    if (buckets.length > maxBars) {
      buckets = buckets.sublist(buckets.length - maxBars);
    }

    return buckets;
  }

  List<_BarBucket> _fillMissingBuckets(
    List<_BarBucket> existing,
    DateTime from,
    DateTime to,
    _BucketMode mode,
  ) {
    final byKey = {for (final b in existing) b.key: b};

    final filled = <_BarBucket>[];

    DateTime cursor = _bucketStart(from, mode);
    final end = _bucketStart(to, mode);

    while (!cursor.isAfter(end)) {
      final key = _bucketKey(cursor, mode);
      filled.add(
        byKey[key] ??
            _BarBucket(
              key: key,
              label: _bucketLabel(cursor, mode),
              kwh: 0,
              cost: 0,
            ),
      );

      cursor = _bucketNext(cursor, mode);
    }

    filled.sort((a, b) => a.key.compareTo(b.key));
    return filled;
  }

  // ------------------ UI ------------------

  @override
  Widget build(BuildContext context) {
    final buckets = _buildBuckets();

    return Scaffold(
      bottomNavigationBar: AppBottomNav(
        // ✅ Statistics ανήκει στη "History" περιοχή (currentIndex = 2)
        currentIndex: 2,
        onTap: (i) {
          switch (i) {
            case 0:
              context.go('/map');
              break;
            case 1:
              context.go('/saved');
              break;
            case 2:
              // Είμαστε σε statistics, αλλά το tab είναι "History"
              // Ο χρήστης αν πατήσει History, τον πάμε στο βασικό history page
              context.go('/history');
              break;
            case 3:
              context.go('/profile');
              break;
            default:
              break;
          }
        },
      ),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text('Statistics'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: const Icon(Icons.tune),
            onPressed: _openFilters,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            _FilterChipBar(label: filter.label, onTap: _openFilters),
            const SizedBox(height: 12),
            if (_loading) const _InlineStatus(text: 'Loading...'),
            if (_error != null) _InlineStatus(text: _error!, isError: true),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _BigMetric(
                    value: '${_totalKwh.toStringAsFixed(1)} kWh',
                    label: 'Total',
                  ),
                ),
                Expanded(
                  child: _BigMetric(
                    value: '€ ${_totalCostEur.toStringAsFixed(2)}',
                    label: 'Cost',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            _ChartCard(
              title: 'Cost',
              subtitle: '€ over time',
              buckets: buckets,
              valueSelector: (b) => b.cost,
              valueFormat: (v) => '€${v.toStringAsFixed(0)}',
            ),

            const SizedBox(height: 14),

            _ChartCard(
              title: 'Energy',
              subtitle: 'kWh over time',
              buckets: buckets,
              valueSelector: (b) => b.kwh,
              valueFormat: (v) => v.toStringAsFixed(0),
            ),
          ],
        ),
      ),
    );
  }
}

/* ------------------ UI widgets ------------------ */

class _FilterChipBar extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _FilterChipBar({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEDEDED),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
  }
}

class _InlineStatus extends StatelessWidget {
  final String text;
  final bool isError;

  const _InlineStatus({required this.text, this.isError = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFE4E4) : const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isError ? const Color(0xFFB71C1C) : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _BigMetric extends StatelessWidget {
  final String value;
  final String label;

  const _BigMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<_BarBucket> buckets;
  final double Function(_BarBucket b) valueSelector;
  final String Function(double v) valueFormat;

  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.buckets,
    required this.valueSelector,
    required this.valueFormat,
  });

  @override
  Widget build(BuildContext context) {
    final values = buckets.map(valueSelector).toList();
    final maxV = values.isEmpty ? 1.0 : values.reduce((a, b) => a > b ? a : b);
    final safeMax = maxV <= 0 ? 1.0 : maxV;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Colors.black54,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 220,
            child: buckets.isEmpty
                ? const Center(
                    child: Text(
                      'No data for this period',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < buckets.length; i++) ...[
                        Expanded(
                          child: _BarWithLabel(
                            label: buckets[i].label,
                            value: valueSelector(buckets[i]),
                            normalized: (valueSelector(buckets[i]) / safeMax)
                                .clamp(0.0, 1.0),
                            valueText: valueFormat(valueSelector(buckets[i])),
                          ),
                        ),
                        if (i != buckets.length - 1) const SizedBox(width: 10),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _BarWithLabel extends StatelessWidget {
  final String label;
  final double value;
  final double normalized;
  final String valueText;

  const _BarWithLabel({
    required this.label,
    required this.value,
    required this.normalized,
    required this.valueText,
  });

  @override
  Widget build(BuildContext context) {
    final barHeight = 20 + (normalized * 140);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (value > 0.0001)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              valueText,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.black54,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          )
        else
          const SizedBox(height: 16),
        Container(
          height: barHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF8E8A8A),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.black54,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/* ------------------ bucketing model + helpers ------------------ */

enum _BucketMode { daily, weekly, monthly, yearly }

class _BarBucket {
  final String key;
  final String label;
  final double kwh;
  final double cost;

  const _BarBucket({
    required this.key,
    required this.label,
    required this.kwh,
    required this.cost,
  });

  _BarBucket copyWith({String? key, String? label, double? kwh, double? cost}) {
    return _BarBucket(
      key: key ?? this.key,
      label: label ?? this.label,
      kwh: kwh ?? this.kwh,
      cost: cost ?? this.cost,
    );
  }
}

DateTime _bucketStart(DateTime d, _BucketMode mode) {
  switch (mode) {
    case _BucketMode.daily:
      return DateTime(d.year, d.month, d.day);
    case _BucketMode.weekly:
      final delta = d.weekday - DateTime.monday;
      final start =
          DateTime(d.year, d.month, d.day).subtract(Duration(days: delta));
      return start;
    case _BucketMode.monthly:
      return DateTime(d.year, d.month, 1);
    case _BucketMode.yearly:
      return DateTime(d.year, 1, 1);
  }
}

DateTime _bucketNext(DateTime d, _BucketMode mode) {
  switch (mode) {
    case _BucketMode.daily:
      return d.add(const Duration(days: 1));
    case _BucketMode.weekly:
      return d.add(const Duration(days: 7));
    case _BucketMode.monthly:
      return DateTime(d.year, d.month + 1, 1);
    case _BucketMode.yearly:
      return DateTime(d.year + 1, 1, 1);
  }
}

String _bucketKey(DateTime d, _BucketMode mode) {
  switch (mode) {
    case _BucketMode.daily:
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    case _BucketMode.weekly:
      final s = _bucketStart(d, _BucketMode.weekly);
      final week = _weekOfYear(s);
      return '${s.year}-W${week.toString().padLeft(2, '0')}';
    case _BucketMode.monthly:
      return '${d.year}-${d.month.toString().padLeft(2, '0')}';
    case _BucketMode.yearly:
      return '${d.year}';
  }
}

String _bucketLabel(DateTime d, _BucketMode mode) {
  switch (mode) {
    case _BucketMode.daily:
      return _dateShort(d);
    case _BucketMode.weekly:
      final s = _bucketStart(d, _BucketMode.weekly);
      final w = _weekOfYear(s);
      return 'W${w.toString().padLeft(2, '0')}';
    case _BucketMode.monthly:
      return _monthShort(d.month);
    case _BucketMode.yearly:
      return '${d.year}';
  }
}

int _weekOfYear(DateTime d) {
  final startOfYear = DateTime(d.year, 1, 1);
  final diffDays = d.difference(startOfYear).inDays;
  return (diffDays ~/ 7) + 1;
}

String _monthShort(int m) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return months[(m - 1).clamp(0, 11)];
}

String _dateShort(DateTime d) {
  return '${_monthShort(d.month)} ${d.day.toString().padLeft(2, '0')}';
}
