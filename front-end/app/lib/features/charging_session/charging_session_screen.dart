import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/charging_session_store.dart';

class ChargingSessionScreen extends StatefulWidget {
  const ChargingSessionScreen({super.key});

  @override
  State<ChargingSessionScreen> createState() => _ChargingSessionScreenState();
}

class _ChargingSessionScreenState extends State<ChargingSessionScreen> {
  Timer? _timer;

  int _batteryPercentage = 20;
  double _kwh = 0.0;
  double _fee = 0.0;
  final double _pricePerKwh = 0.45;

  String? _stationId;
  bool _paused = false;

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

        if (_batteryPercentage >= 100) {
          _batteryPercentage = 100;
          _goToComplete(); // auto-finish at 100%
        }
      });
    });
  }

  void _pauseCharging() {
    _timer?.cancel();
    if (_stationId != null) ChargingSessionStore.pause(_stationId!);
    setState(() => _paused = true);
  }

  void _resumeCharging() {
    if (_stationId != null) ChargingSessionStore.start(_stationId!);
    setState(() => _paused = false);
    _startSimulation();
  }

  void _goToComplete() {
    _timer?.cancel();

    // ✅ FIX: όταν τελειώνει, καθαρίζουμε το store
    if (_stationId != null) ChargingSessionStore.finish(_stationId!);

    // ✅ push (όχι go) για να μην κάνει refresh ο Map όταν επιστρέφουμε
    context.push(
      '/charging_complete',
      extra: {
        'battery': _batteryPercentage,
        'fee': _fee,
        'kwh': _kwh,
        if (_stationId != null) 'stationId': _stationId,
      },
    );
  }

  String _formatTime(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Παίρνουμε stationId από extra 1 φορά
    final extra = GoRouterState.of(context).extra;
    if (_stationId == null && extra is Map<String, dynamic>) {
      final sid = extra['stationId'];
      if (sid is String) {
        _stationId = sid;

        // Αν υπάρχει paused session, ανοίγουμε paused.
        _paused = ChargingSessionStore.canResume(sid);

        // Αν ΔΕΝ είναι paused, ξεκινάει νέο session.
        if (!_paused) ChargingSessionStore.start(sid);
      }
    }

    final seconds = (_kwh * 10).toInt();

    return Scaffold(
      backgroundColor: Colors.white,
      // ❌ No AppBar -> no back arrow
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            const Text(
              'Charging Session',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const Spacer(),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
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
                      onPressed: _paused ? null : _pauseCharging,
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
            const SizedBox(height: 16),
          ],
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
