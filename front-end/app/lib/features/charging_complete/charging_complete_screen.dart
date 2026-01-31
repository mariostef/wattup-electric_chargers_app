import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ChargingCompleteScreen extends StatelessWidget {
  const ChargingCompleteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 🔹 Παίρνουμε δεδομένα από το charging session
    final extra = GoRouterState.of(context).extra as Map<String, dynamic>?;

    final int battery = extra?['battery'] ?? 0;
    final double fee = extra?['fee'] ?? 0.0;
    final double kwh = extra?['kwh'] ?? 0.0;
    final String? stationId = extra?['stationId'];
    final String? pointId = extra?['pointId'];
    final double pricePerKwh =
        double.tryParse((extra?['pricePerKwh'] ?? 0).toString()) ?? 0.0;
    final String? starttime = extra?['starttime'];
    final String? endtime = extra?['endtime'];
    final int startsoc = extra?['startsoc'] ?? 0;
    final int endsoc = extra?['endsoc'] ?? battery;
    final String? stopReason = extra?['stopReason'];
    final int? bookingId = extra?['bookingId'];
    final String? bookingEnd = extra?['bookingEnd']?.toString();
    final String? reservationEnd = extra?['reservationEnd']?.toString();

    final String title = battery >= 100
        ? "Charging 100% Complete!"
        : "Charging Stopped at $battery%";

    return Scaffold(
      backgroundColor: Colors.white,

      // ❌ ΔΕΝ ΥΠΑΡΧΕΙ AppBar → άρα ούτε back arrow
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E0E0),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Column(
                          children: [
                            const CircleAvatar(
                              backgroundColor: Colors.white,
                              radius: 40,
                              child: Icon(Icons.check, size: 40, color: Colors.black),
                            ),
                            const SizedBox(height: 30),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 15),
                            Text(
                              "Total energy: ${kwh.toStringAsFixed(1)} kWh\n"
                              "Fee: €${fee.toStringAsFixed(2)}",
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 40),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: () {
                                  // ✅ FIX: push (όχι go) ώστε να κρατηθεί ο Map κάτω στο stack
                                  context.push(
                                    '/payment',
                                    extra: {
                                      'battery': battery,
                                      'fee': fee,
                                      'kwh': kwh,
                                      'pricePerKwh': pricePerKwh,
                                      'starttime': starttime,
                                      'endtime': endtime,
                                      'startsoc': startsoc,
                                      'endsoc': endsoc,
                                      if (stationId != null) 'stationId': stationId,
                                      if (pointId != null) 'pointId': pointId,
                                      if (stopReason != null) 'stopReason': stopReason,
                                      if (bookingId != null) 'bookingId': bookingId,
                                      if (bookingEnd != null) 'bookingEnd': bookingEnd,
                                      if (reservationEnd != null)
                                        'reservationEnd': reservationEnd,
                                    },
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: const Text(
                                  "Continue to Payment",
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
