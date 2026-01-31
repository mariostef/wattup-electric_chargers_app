// lib/features/transaction_details/transaction_details.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/transactions/tx.dart';
import '../../shared/widgets/app_bottom_nav.dart';

class TransactionDetailsPage extends StatelessWidget {
  final Tx tx;

  const TransactionDetailsPage({super.key, required this.tx});

  @override
  Widget build(BuildContext context) {
    final title = tx.stationName ?? _fallbackStationName(tx);

    // ✅ null-safe fallbacks (για να μην είναι κόκκινο)
    final kwh = tx.totalKwh;
    final cost = tx.costEur;
    final totalSeconds =
        tx.durationSeconds > 0 ? tx.durationSeconds : tx.durationMinutes * 60;

    return Scaffold(
      bottomNavigationBar: AppBottomNav(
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
        title: const Text(''),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 24),

              // Totals row (kWh + cost)
              Row(
                children: [
                  Expanded(
                    child: _BigStat(
                      value: '${kwh.toStringAsFixed(1)} kWh',
                      label: 'Total',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _BigStat(
                      value: '€ ${cost.toStringAsFixed(2)}',
                      label: 'Cost',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Duration (left aligned like the wireframe)
              Align(
                alignment: Alignment.centerLeft,
                child: _BigStat(
                  alignLeft: true,
                  value: _formatDuration(totalSeconds),
                  label: 'Duration',
                ),
              ),

              const SizedBox(height: 26),

              // Chart
              Container(
                width: double.infinity,
                height: 260,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEDED),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _LineChart(
                  series: (tx.energySeries.isNotEmpty)
                      ? tx.energySeries
                      : const [0.2, 0.6, 0.35, 0.55, 0.85, 0.65],
                ),
              ),

              const SizedBox(height: 10),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Energy over time',
                  style: TextStyle(
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fallbackStationName(Tx tx) {
    final parts = tx.title.split('—');
    if (parts.length >= 2) return parts.last.trim();
    return tx.title;
  }

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '<1m';
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class _BigStat extends StatelessWidget {
  final String value;
  final String label;
  final bool alignLeft;

  const _BigStat({
    required this.value,
    required this.label,
    this.alignLeft = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignLeft
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

/// Simple line chart χωρίς dependencies (CustomPainter)
class _LineChart extends StatelessWidget {
  final List<double> series; // ✅ one line, no syntax weirdness

  const _LineChart({required this.series});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LineChartPainter(series),
      child: const SizedBox.expand(),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double> series;

  _LineChartPainter(this.series);

  @override
  void paint(Canvas canvas, Size size) {
    if (series.length < 2) return;

    final minV = series.reduce((a, b) => a < b ? a : b);
    final maxV = series.reduce((a, b) => a > b ? a : b);
    final range = (maxV - minV).abs() < 1e-9 ? 1.0 : (maxV - minV);

    final pts = <Offset>[];
    for (int i = 0; i < series.length; i++) {
      final t = i / (series.length - 1);
      final vNorm = (series[i] - minV) / range;
      final x = t * size.width;
      final y = (1 - vNorm) * size.height;
      pts.add(Offset(x, y));
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    if (oldDelegate.series.length != series.length) return true;
    for (int i = 0; i < series.length; i++) {
      if (oldDelegate.series[i] != series[i]) return true;
    }
    return false;
  }
}
