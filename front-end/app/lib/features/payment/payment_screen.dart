import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/charging/charging_api_factory.dart';
import '../../data/points/points_refresh_store.dart';
import '../../data/transactions/transactions_refresh_store.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  int selectedMethod = 0;
  bool loading = false;
  String? error;

  @override
  Widget build(BuildContext context) {
    final extra = GoRouterState.of(context).extra as Map<String, dynamic>?;
    final double fee = extra?['fee'] ?? 0.0;
    final int battery = extra?['battery'] ?? 0;
    final double kwh = extra?['kwh'] ?? 0.0;
    final double pricePerKwh =
        double.tryParse((extra?['pricePerKwh'] ?? 0).toString()) ?? 0.0;
    final String? stationId = extra?['stationId']?.toString();
    final String? pointId = extra?['pointId']?.toString();
    final String? starttime = extra?['starttime']?.toString();
    final String? endtime = extra?['endtime']?.toString();
    final int startsoc = extra?['startsoc'] ?? 0;
    final int endsoc = extra?['endsoc'] ?? battery;
    final String? stopReason = extra?['stopReason']?.toString();
    final int? bookingId = extra?['bookingId'];
    final String? bookingEnd = extra?['bookingEnd']?.toString();
    final String? reservationEnd = extra?['reservationEnd']?.toString();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Payment",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Charge: $battery%",
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Total",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      "€${fee.toStringAsFixed(2)}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              _Option(
                text: "Google Pay",
                selected: selectedMethod == 0,
                onTap: () => setState(() => selectedMethod = 0),
              ),
              const SizedBox(height: 10),
              _Option(
                text: "Apple Pay",
                selected: selectedMethod == 1,
                onTap: () => setState(() => selectedMethod = 1),
              ),
              const SizedBox(height: 10),
              _Option(
                text: "Credit Card .... 5576",
                selected: selectedMethod == 2,
                onTap: () => setState(() => selectedMethod = 2),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(
                    color: Color(0xFFB71C1C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: loading
                      ? null
                      : () async {
                          if (loading) return;
                          setState(() {
                            loading = true;
                            error = null;
                          });

                          try {
                            if (stationId == null ||
                                pointId == null ||
                                starttime == null ||
                                endtime == null) {
                              throw Exception('Missing session data');
                            }

                            final api = buildChargingApi();
                            final method = _paymentMethodLabel(selectedMethod);
                            final result = await api.completeSession(
                              userId: AppConfig.userId,
                              stationId: stationId,
                              pointId: pointId,
                              starttime: starttime,
                              endtime: endtime,
                              totalkwh: kwh,
                              kwhprice: pricePerKwh,
                              amount: fee,
                              startsoc: startsoc,
                              endsoc: endsoc,
                              paymentMethod: method,
                              paymentStatus: 'charged',
                              status: 'completed',
                              stopReason: stopReason,
                            );

                            if (!mounted) return;
                            PointsRefreshStore.refresh();
                            TransactionsRefreshStore.refresh();
                            context.push(
                              '/rating',
                              extra: {
                                'stationId': stationId,
                                'pointId': pointId,
                                'sessionId': result.sessionId,
                                'transactionId': result.transactionId,
                                if (bookingId != null) 'bookingId': bookingId,
                                if (bookingEnd != null) 'bookingEnd': bookingEnd,
                                if (reservationEnd != null)
                                  'reservationEnd': reservationEnd,
                              },
                            );
                          } catch (e) {
                            if (!mounted) return;
                            setState(() => error = e.toString());
                          } finally {
                            if (!mounted) return;
                            setState(() => loading = false);
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: Text(
                    loading ? "Processing..." : "Pay Now",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _paymentMethodLabel(int idx) {
    switch (idx) {
      case 0:
        return 'Google Pay';
      case 1:
        return 'Apple Pay';
      default:
        return 'Credit Card';
    }
  }
}

class _Option extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _Option({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (selected) const Icon(Icons.check_circle, color: Colors.black),
          ],
        ),
      ),
    );
  }
}
