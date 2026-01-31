import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/bookings/booking_api_factory.dart';
import '../../data/bookings/booking_models.dart';
import '../../data/points/points_refresh_store.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  String? stationId;
  String? pointId;

  DateTime? startTime;
  DateTime? endTime;
  List<BookingSlot> booked = const [];

  bool loading = false;
  String? error;
  bool _loadedExtra = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedExtra) return;
    final extra = GoRouterState.of(context).extra;
    if (extra is Map<String, dynamic>) {
      stationId = extra['stationId']?.toString();
      pointId = extra['pointId']?.toString();
    }
    _loadedExtra = true;
    _loadBookedSlots();
  }

  Future<void> _loadBookedSlots() async {
    final pid = pointId;
    if (pid == null) return;
    try {
      final api = buildBookingApi();
      final slots = await api.fetchBookedSlots(pid);
      if (!mounted) return;
      setState(() {
        booked = slots;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    }
  }

  Future<void> _confirm() async {
    if (stationId == null || pointId == null) return;
    if (startTime == null || endTime == null) return;
    if (!_isWithinMaxHour()) return;
    if (_overlapsBooked()) {
      setState(() => error = 'Selected slot overlaps a booked slot');
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final api = buildBookingApi();
      await api.createBooking(
        userId: AppConfig.userId,
        stationId: stationId!,
        pointId: pointId!,
        start: startTime!,
        end: endTime!,
      );
      PointsRefreshStore.refresh();
      if (!mounted) return;
      context.push('/booking_success');
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => error = _prettyBookingError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Book a Charger',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => context.go('/map'),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Time',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeBox(
                            label: 'Start',
                            value: startTime == null
                                ? 'Select'
                                : _fmt(startTime!),
                            onTap: () => _pickStart(context),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TimeBox(
                            label: 'End',
                            value: endTime == null ? 'Select' : _fmt(endTime!),
                            onTap: () => _pickEnd(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isWithinMaxHour()
                          ? 'Max duration: 60 minutes'
                          : 'End time must be within 60 minutes from start',
                      style: TextStyle(
                        color: _isWithinMaxHour()
                            ? Colors.black54
                            : const Color(0xFFB71C1C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          error!,
                          style: const TextStyle(
                            color: Color(0xFFB71C1C),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Booked Slots',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (booked.isEmpty)
                      const Text('No booked slots')
                    else
                      Column(
                        children: booked
                            .map(
                              (b) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _BookedSlotRow(
                                  start: b.start,
                                  end: b.end,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + bottomInset),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: (!loading &&
                          startTime != null &&
                          endTime != null &&
                          _isWithinMaxHour())
                      ? _confirm
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    loading ? 'Booking...' : 'Confirm Booking',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickStart(BuildContext context) async {
    final date = await _pickDateCupertino(
      context,
      initial: DateTime.now(),
      min: DateTime.now(),
      max: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null) return;
    final time = await _pickTimeCupertino(
      context,
      initial: TimeOfDay.now(),
    );
    if (time == null) return;
    final dt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      startTime = dt;
      endTime = null;
    });
  }

  Future<void> _pickEnd(BuildContext context) async {
    if (startTime == null) return;
    final time = await _pickTimeCupertino(
      context,
      initial: TimeOfDay.fromDateTime(
        startTime!.add(const Duration(hours: 1)),
      ),
    );
    if (time == null) return;
    final dt = DateTime(
      startTime!.year,
      startTime!.month,
      startTime!.day,
      time.hour,
      time.minute,
    );
    setState(() => endTime = dt);
  }

  Future<DateTime?> _pickDateCupertino(
    BuildContext context, {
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

  Future<TimeOfDay?> _pickTimeCupertino(
    BuildContext context, {
    required TimeOfDay initial,
  }) async {
    TimeOfDay temp = initial;
    return showModalBottomSheet<TimeOfDay>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        final safeBottom = MediaQuery.of(ctx).padding.bottom;
        return SafeArea(
          top: false,
          child: SizedBox(
            height: 280 + safeBottom,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(temp),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    initialDateTime: DateTime(
                      0,
                      1,
                      1,
                      temp.hour,
                      temp.minute,
                    ),
                    onDateTimeChanged: (dt) {
                      temp = TimeOfDay(hour: dt.hour, minute: dt.minute);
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

  bool _isWithinMaxHour() {
    if (startTime == null || endTime == null) return false;
    if (endTime!.isBefore(startTime!)) return false;
    return endTime!.difference(startTime!).inMinutes <= 60;
  }

  bool _overlapsBooked() {
    if (startTime == null || endTime == null) return false;
    for (final b in booked) {
      final overlap = !(endTime!.isAtSameMomentAs(b.start) ||
          endTime!.isBefore(b.start) ||
          startTime!.isAtSameMomentAs(b.end) ||
          startTime!.isAfter(b.end));
      if (overlap) return true;
    }
    return false;
  }

  String _fmt(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }

  String _prettyBookingError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final backendError =
        data is Map<String, dynamic> ? (data['error']?.toString() ?? '') : '';
    final debug =
        data is Map<String, dynamic> ? (data['debuginfo']?.toString() ?? '') : '';

    if (status == 409) {
      return 'Δεν γίνεται κράτηση: ο φορτιστής είναι ήδη booked σε αυτό το χρονικό διάστημα.';
    }
    if (status == 400) {
      if (backendError.contains('busy')) {
        return 'Δεν γίνεται κράτηση: ο φορτιστής είναι busy αυτή την ώρα.';
      }
      if (backendError.contains('future')) {
        return 'Η κράτηση πρέπει να είναι σε μελλοντική ώρα.';
      }
      if (backendError.contains('max')) {
        return 'Η κράτηση μπορεί να είναι έως 1 ώρα.';
      }
      return 'Δεν γίνεται κράτηση. Έλεγξε το χρονικό διάστημα.';
    }
    if (backendError.isNotEmpty || debug.isNotEmpty) {
      return [backendError, debug].where((s) => s.isNotEmpty).join(' • ');
    }
    return 'Σφάλμα κράτησης. Δοκίμασε ξανά.';
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _TimeBox({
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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEDEDED),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(value),
          ],
        ),
      ),
    );
  }
}

class _BookedSlotRow extends StatelessWidget {
  final DateTime start;
  final DateTime end;

  const _BookedSlotRow({required this.start, required this.end});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock),
          const SizedBox(width: 10),
          Expanded(child: Text('${_fmt(start)} → ${_fmt(end)}')),
        ],
      ),
    );
  }

  String _fmt(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }
}
