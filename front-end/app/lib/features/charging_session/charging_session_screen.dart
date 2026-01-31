import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/bookings/booking_api_factory.dart';
import '../../data/charging/charging_api_factory.dart';
import '../../data/charging_session_store.dart';

class ChargingSessionScreen extends StatefulWidget {
  const ChargingSessionScreen({super.key});

  @override
  State<ChargingSessionScreen> createState() => _ChargingSessionScreenState();
}

class _ChargingSessionScreenState extends State<ChargingSessionScreen> {
  Timer? _timer;
  bool _finishing = false;

  int _batteryPercentage = 20;
  double _kwh = 0.0;
  double _fee = 0.0;
  double _pricePerKwh = 0.45;

  String? _stationId;
  String? _pointId;
  bool _paused = false;
  DateTime? _startTime;
  int _startSoc = 20;
  DateTime? _nextBookingStart;
  int? _bookingId;
  DateTime? _bookingEnd;
  DateTime? _reservationEnd;
  String? _stopReason;

  @override
  void initState() {
    super.initState();
    _startSimulation();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startSimulation() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_paused) return;

      setState(() {
        if (_batteryPercentage < 100) {
          _batteryPercentage += 2;
          _kwh += 1.5;
          _fee = _kwh * _pricePerKwh;
        }

        if (_nextBookingStart != null &&
            DateTime.now().isAfter(_nextBookingStart!)) {
          _stopReason = 'booking_start';
          _goToComplete();
        }

        if (_batteryPercentage >= 100) {
          _batteryPercentage = 100;
          _stopReason = 'completed';
          _goToComplete(); // auto-finish at 100%
        }
      });
    });
  }

  void _pauseCharging() {
    _timer?.cancel();
    if (_stationId != null) ChargingSessionStore.pause(_stationId!);
    if (_pointId != null) {
      buildChargingApi()
          .updatePointStatus(pointId: _pointId!, status: 'reserved');
    }
    setState(() => _paused = true);
  }

  Future<void> _onStopCharging() async {
    _pauseCharging();
  }

  void _resumeCharging() {
    if (_stationId != null) ChargingSessionStore.start(_stationId!);
    if (_pointId != null) {
      buildChargingApi()
          .updatePointStatus(pointId: _pointId!, status: 'charging');
    }
    setState(() => _paused = false);
    _startSimulation();
  }

  void _goToComplete() {
    if (_finishing) return;
    _finishing = true;
    _timer?.cancel();

    // ✅ FIX: όταν τελειώνει, καθαρίζουμε το store
    if (_stationId != null) ChargingSessionStore.finish(_stationId!);

    final endTime = DateTime.now();

    // ✅ push (όχι go) για να μην κάνει refresh ο Map όταν επιστρέφουμε
    context.push(
      '/charging_complete',
      extra: {
        'battery': _batteryPercentage,
        'fee': _fee,
        'kwh': _kwh,
        'pricePerKwh': _pricePerKwh,
        'starttime': _startTime != null ? _fmtTs(_startTime!) : null,
        'endtime': _fmtTs(endTime),
        'startsoc': _startSoc,
        'endsoc': _batteryPercentage,
        if (_stationId != null) 'stationId': _stationId,
        if (_pointId != null) 'pointId': _pointId,
        if (_bookingId != null) 'bookingId': _bookingId,
        if (_bookingEnd != null)
          'bookingEnd': _bookingEnd!.toIso8601String(),
        if (_reservationEnd != null)
          'reservationEnd': _reservationEnd!.toIso8601String(),
        if (_stopReason != null) 'stopReason': _stopReason,
      },
    );
  }

  String _formatTime(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtTs(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min:$s';
  }

  DateTime? _parseTs(String s) {
    var v = s;
    if (v.contains(' ') && !v.contains('T')) {
      v = v.replaceFirst(' ', 'T');
    }
    if (RegExp(r'\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$').hasMatch(v)) {
      v = '${v}:00';
    }
    try {
      return DateTime.parse(v);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Παίρνουμε stationId από extra 1 φορά
    final extra = GoRouterState.of(context).extra;
    if (_stationId == null && extra is Map<String, dynamic>) {
      final sid = extra['stationId'];
      final pid = extra['pointId'];
      final price = extra['pricePerKwh'];
      final nextStart = extra['nextBookingStart'];
      final bookingId = extra['bookingId'];
      final bookingEnd = extra['bookingEnd'];
      final reservationEnd = extra['reservationEndTime'];
      if (sid is String) {
        _stationId = sid;

        // Αν υπάρχει paused session, ανοίγουμε paused.
        _paused = ChargingSessionStore.canResume(sid);

        // Αν ΔΕΝ είναι paused, ξεκινάει νέο session.
        if (!_paused) ChargingSessionStore.start(sid);
      }
      if (pid is String) _pointId = pid;
      if (price != null) {
        _pricePerKwh = double.tryParse(price.toString()) ?? _pricePerKwh;
      }
      if (nextStart != null && nextStart.toString().isNotEmpty) {
        _nextBookingStart = _parseTs(nextStart.toString());
      }
      if (bookingId != null) {
        _bookingId = int.tryParse(bookingId.toString());
      }
      if (bookingEnd != null && bookingEnd.toString().isNotEmpty) {
        _bookingEnd = _parseTs(bookingEnd.toString());
      }
      if (reservationEnd != null && reservationEnd.toString().isNotEmpty) {
        _reservationEnd = _parseTs(reservationEnd.toString());
      }
      if (_startTime == null) {
        _startTime = DateTime.now();
        _startSoc = _batteryPercentage;
      }
      if (_pointId != null) {
        buildChargingApi().updatePointStatus(
          pointId: _pointId!,
          status: 'charging',
        );
      }
    }

    final seconds = (_kwh * 10).toInt();

    return Scaffold(
      backgroundColor: Colors.white,
      // ❌ No AppBar -> no back arrow
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Text(
                        'Charging Session',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E0E0),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.electric_bolt_outlined, size: 50),
                            Text(
                              "${_kwh.toStringAsFixed(1)} kWh",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 36),
                            Row(
                              children: [
                                Expanded(
                                  child: _StatBox(
                                    title: "Time",
                                    value: _formatTime(seconds),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _StatBox(
                                    title: "Battery",
                                    value: "$_batteryPercentage%",
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _StatBox(
                                    title: "Fee",
                                    value: "€${_fee.toStringAsFixed(2)}",
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),

                            // STOP => pause (ΔΕΝ πάει σε άλλη σελίδα)
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _paused ? null : _onStopCharging,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.red,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: const Text(
                                  "Stop Charging",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // RESUME
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: FilledButton(
                                onPressed: _paused ? _resumeCharging : null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF137A2A),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: const Text(
                                  "Resume Charging",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // FINISH / SUMMARY
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: OutlinedButton(
                                onPressed: _paused ? _goToComplete : null,
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.black, width: 1.5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  backgroundColor: Colors.white,
                                ),
                                child: const Text(
                                  "Finish / Summary",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String title;
  final String value;
  const _StatBox({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(title),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
