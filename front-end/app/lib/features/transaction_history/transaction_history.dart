// lib/features/transaction_history/transaction_history.dart
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/transactions/transactions_repository_factory.dart';
import '../../data/transactions/transactions_repository.dart';
import '../../data/transactions/transactions_refresh_store.dart';
import '../../data/transactions/tx.dart';

class TransactionHistoryPage extends StatefulWidget {
  const TransactionHistoryPage({super.key});

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  TxFilter filter = TxFilter.none();
  late final TransactionsRepository _repo;
  Future<List<Tx>>? _future;
  List<Tx> _items = const [];
  String? _error;
  bool _loading = false;
  late final VoidCallback _refreshListener;

  List<Tx> get _filtered {
    final all = _items;
    final filtered = List<Tx>.from(filter.apply(all))
      ..sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  Map<String, List<Tx>> get _grouped {
    final m = <String, List<Tx>>{};
    for (final tx in _filtered) {
      final key = _monthTitle(tx.date);
      m.putIfAbsent(key, () => <Tx>[]).add(tx);
    }
    return m;
  }

  Future<void> _openFilters() async {
    final updated = await showTxFilters(context, initial: filter);
    if (!mounted) return;
    if (updated != null) {
      setState(() => filter = updated);
      _load();
    }
  }

  void _openStatistics() {
    // outside tabs route
    context.push('/statistics', extra: filter);
  }

  void _openDetails(Tx tx) {
    // outside tabs route
    context.push('/transaction-details', extra: tx);
  }

  @override
  void initState() {
    super.initState();
    _repo = buildTransactionsRepository();
    _refreshListener = () {
      if (!mounted) return;
      _load();
    };
    TransactionsRefreshStore.tick.addListener(_refreshListener);
    _load();
  }

  @override
  void dispose() {
    TransactionsRefreshStore.tick.removeListener(_refreshListener);
    super.dispose();
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
      _future = _repo.fetchTransactions(
        userId: AppConfig.userId,
        from: filter.from,
        to: filter.to,
      );
    });

    _future!.then((list) {
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    }).catchError((e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _grouped;

    // ✅ NOTE:
    // Δεν βάζουμε AppBottomNav εδώ.
    // Το bottom nav είναι στο TabsScaffold (StatefulShellRoute).
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false, // ✅ no back arrow (tabs screen)
        title: const Text('Transaction History'),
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
            _FilterChipBar(
              label: filter.label,
              onTap: _openFilters,
              onStatistics: _openStatistics,
            ),
            const SizedBox(height: 12),
            if (_loading) const _InlineStatus(text: 'Loading...'),
            if (_error != null) _InlineStatus(text: _error!, isError: true),
            if (_filtered.isEmpty)
              _EmptyState(
                title: 'No transactions',
                subtitle: 'Try changing your filters.',
                onReset: () {
                  setState(() => filter = TxFilter.none());
                  _load();
                },
              )
            else
              ...grouped.entries.expand(
                (e) => [
                  _SectionTitle(e.key),
                  const SizedBox(height: 10),
                  ...e.value.map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        onTap: () => _openDetails(t),
                        borderRadius: BorderRadius.circular(18),
                        child: _TransactionTile(tx: t),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/* ------------------ UI small widgets ------------------ */

class _FilterChipBar extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final VoidCallback onStatistics;

  const _FilterChipBar({
    required this.label,
    required this.onTap,
    required this.onStatistics,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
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
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: onStatistics,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: const Text(
              'Statistics',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onReset;

  const _EmptyState({
    required this.title,
    required this.subtitle,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          const Icon(Icons.receipt_long, size: 36),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, height: 1.3),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 42,
            child: OutlinedButton(
              onPressed: onReset,
              child: const Text('Reset filters'),
            ),
          ),
        ],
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
      margin: const EdgeInsets.only(bottom: 12),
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

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final Tx tx;
  const _TransactionTile({required this.tx});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            offset: Offset(0, 6),
            color: Color(0x14000000),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEDEDED),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(tx.kind == TxKind.charge ? Icons.bolt : Icons.undo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_dateShort(tx.date)} • ${tx.subtitle}',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                tx.amountEur,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: tx.kind == TxKind.charge
                      ? Colors.black
                      : const Color(0xFF137A2A),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tx.status == TxStatus.success
                      ? const Color(0xFFDFF7E3)
                      : tx.status == TxStatus.pending
                      ? const Color(0xFFFFF2CC)
                      : const Color(0xFFFFE1E1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tx.statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: tx.status == TxStatus.success
                        ? const Color(0xFF137A2A)
                        : tx.status == TxStatus.pending
                        ? const Color(0xFF7A5A13)
                        : const Color(0xFF8A1A1A),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/* ------------------ Filters model + sheet ------------------ */

enum TxFilterPreset { none, thisWeek, thisMonth, thisYear, custom }

class TxFilter {
  final TxFilterPreset preset;
  final DateTime? from; // inclusive
  final DateTime? to; // inclusive

  const TxFilter({required this.preset, required this.from, required this.to});

  factory TxFilter.thisWeek() {
    final now = DateTime.now();
    final weekday = now.weekday; // Mon=1..Sun=7
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: weekday - 1));
    final end = DateTime(start.year, start.month, start.day + 6, 23, 59, 59);
    return TxFilter(
      preset: TxFilterPreset.thisWeek,
      from: _startOfDay(start),
      to: _endOfDay(end),
    );
  }

  factory TxFilter.thisMonth() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    return TxFilter(preset: TxFilterPreset.thisMonth, from: start, to: end);
  }

  factory TxFilter.thisYear() {
    final now = DateTime.now();
    final start = DateTime(now.year, 1, 1);
    final end = DateTime(now.year, 12, 31, 23, 59, 59);
    return TxFilter(preset: TxFilterPreset.thisYear, from: start, to: end);
  }

  factory TxFilter.custom({required DateTime from, required DateTime to}) =>
      TxFilter(
        preset: TxFilterPreset.custom,
        from: _startOfDay(from),
        to: _endOfDay(to),
      );

  factory TxFilter.none() =>
      const TxFilter(preset: TxFilterPreset.none, from: null, to: null);

  String get label {
    switch (preset) {
      case TxFilterPreset.none:
        return 'All time';
      case TxFilterPreset.thisWeek:
        return 'This week';
      case TxFilterPreset.thisMonth:
        return 'This month';
      case TxFilterPreset.thisYear:
        return 'This year';
      case TxFilterPreset.custom:
        if (from == null || to == null) return 'Custom';
        return '${_dateYmd(from!)} → ${_dateYmd(to!)}';
    }
  }

  List<Tx> apply(List<Tx> all) {
    if (preset == TxFilterPreset.none || from == null || to == null) return all;
    return all
        .where((t) => !t.date.isBefore(from!) && !t.date.isAfter(to!))
        .toList();
  }
}

Future<TxFilter?> showTxFilters(
  BuildContext context, {
  required TxFilter initial,
}) {
  return showModalBottomSheet<TxFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TxFilterSheet(initial: initial),
  );
}

class _TxFilterSheet extends StatefulWidget {
  final TxFilter initial;
  const _TxFilterSheet({required this.initial});

  @override
  State<_TxFilterSheet> createState() => _TxFilterSheetState();
}

class _TxFilterSheetState extends State<_TxFilterSheet> {
  late TxFilterPreset preset;
  DateTime? from;
  DateTime? to;

  @override
  void initState() {
    super.initState();
    preset = widget.initial.preset;
    from = widget.initial.from;
    to = widget.initial.to;
  }

  void _applyPreset(TxFilterPreset p) {
    setState(() {
      preset = p;
      switch (p) {
        case TxFilterPreset.none:
          from = null;
          to = null;
          break;
        case TxFilterPreset.thisWeek:
          final f = TxFilter.thisWeek();
          from = f.from;
          to = f.to;
          break;
        case TxFilterPreset.thisMonth:
          final f = TxFilter.thisMonth();
          from = f.from;
          to = f.to;
          break;
        case TxFilterPreset.thisYear:
          final f = TxFilter.thisYear();
          from = f.from;
          to = f.to;
          break;
        case TxFilterPreset.custom:
          break;
      }
    });
  }

  Future<void> _pickFrom() async {
    final now = DateTime.now();
    final picked = await _pickDateCupertino(
      initial: from ?? now,
      min: DateTime(now.year - 3),
      max: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      preset = TxFilterPreset.custom;
      from = picked;
      if (to != null && to!.isBefore(picked)) to = picked;
    });
  }

  Future<void> _pickTo() async {
    final now = DateTime.now();
    final picked = await _pickDateCupertino(
      initial: to ?? (from ?? now),
      min: DateTime(now.year - 3),
      max: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      preset = TxFilterPreset.custom;
      to = picked;
      if (from != null && picked.isBefore(from!)) from = picked;
    });
  }

  Future<DateTime?> _pickDateCupertino({
    required DateTime initial,
    required DateTime min,
    required DateTime max,
  }) async {
    DateTime temp = initial;
    return showCupertinoModalPopup<DateTime>(
      context: context,
      builder: (ctx) {
        final safeBottom = MediaQuery.of(ctx).padding.bottom;
        return SafeArea(
          top: false,
          child: Container(
            height: 280 + safeBottom,
            color: Colors.white,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const Spacer(),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(ctx).pop(temp),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: initial,
                    minimumDate: min,
                    maximumDate: max,
                    onDateTimeChanged: (dt) {
                      temp = DateTime(dt.year, dt.month, dt.day);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _reset() {
    final f = TxFilter.none();
    setState(() {
      preset = f.preset;
      from = f.from;
      to = f.to;
    });
  }

  void _apply() {
    TxFilter result;
    if (preset == TxFilterPreset.none) {
      result = TxFilter.none();
    } else if (preset == TxFilterPreset.custom) {
      if (from == null || to == null) return;
      result = TxFilter.custom(from: from!, to: to!);
    } else {
      switch (preset) {
        case TxFilterPreset.none:
          result = TxFilter.none();
          break;
        case TxFilterPreset.thisWeek:
          result = TxFilter.thisWeek();
          break;
        case TxFilterPreset.thisMonth:
          result = TxFilter.thisMonth();
          break;
        case TxFilterPreset.thisYear:
          result = TxFilter.thisYear();
          break;
        case TxFilterPreset.custom:
          result = widget.initial;
          break;
      }
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final customEnabled = preset == TxFilterPreset.custom;
    final canApply =
        preset != TxFilterPreset.custom ||
        (from != null && to != null && !to!.isBefore(from!));

    return Container(
      margin: const EdgeInsets.only(top: 40),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(onPressed: _reset, child: const Text('Reset')),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                child: Column(
                  children: [
                    _SectionCard(
                      title: 'Period',
                      child: Column(
                        children: [
                          _RadioRow(
                            label: 'All time',
                            value: preset == TxFilterPreset.none,
                            onTap: () => _applyPreset(TxFilterPreset.none),
                          ),
                          const SizedBox(height: 8),
                          _RadioRow(
                            label: 'This week',
                            value: preset == TxFilterPreset.thisWeek,
                            onTap: () => _applyPreset(TxFilterPreset.thisWeek),
                          ),
                          const SizedBox(height: 8),
                          _RadioRow(
                            label: 'This month',
                            value: preset == TxFilterPreset.thisMonth,
                            onTap: () => _applyPreset(TxFilterPreset.thisMonth),
                          ),
                          const SizedBox(height: 8),
                          _RadioRow(
                            label: 'This year',
                            value: preset == TxFilterPreset.thisYear,
                            onTap: () => _applyPreset(TxFilterPreset.thisYear),
                          ),
                          const SizedBox(height: 8),
                          _RadioRow(
                            label: 'Custom (from → to)',
                            value: preset == TxFilterPreset.custom,
                            onTap: () => _applyPreset(TxFilterPreset.custom),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Custom range',
                      child: Column(
                        children: [
                          _DateRow(
                            label: 'From',
                            value: from == null ? '—' : _dateYmd(from!),
                            enabled: customEnabled,
                            onTap: customEnabled ? _pickFrom : null,
                          ),
                          const SizedBox(height: 10),
                          _DateRow(
                            label: 'To',
                            value: to == null ? '—' : _dateYmd(to!),
                            enabled: customEnabled,
                            onTap: customEnabled ? _pickTo : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + safeBottom),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: canApply ? _apply : null,
                  child: const Text('Apply'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  final String label;
  final bool value;
  final VoidCallback onTap;

  const _RadioRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Radio<bool>(
              value: true,
              groupValue: value,
              onChanged: (_) => onTap(),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  final String label;
  final String value;
  final bool enabled;
  final VoidCallback? onTap;

  const _DateRow({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/* ------------------ helpers ------------------ */

DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day, 0, 0, 0);
DateTime _endOfDay(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59);

String _monthTitle(DateTime d) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${months[d.month - 1]}, ${d.year}';
}

String _dateYmd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _dateShort(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}';
}
