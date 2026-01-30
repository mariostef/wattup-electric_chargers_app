import '../api/api_client.dart';
import 'booking_models.dart';

class BookingApi {
  final ApiClient client;

  BookingApi(this.client);

  Future<List<BookingSlot>> fetchBookedSlots(String pointId) async {
    final res = await client.dio.get('/api/bookings/$pointId');
    final data = res.data;
    if (data is! List) return [];
    return data.map<BookingSlot>((e) {
      final m = e as Map<String, dynamic>;
      return BookingSlot(
        start: _parseTs(m['starttime']),
        end: _parseTs(m['endtime']),
      );
    }).toList();
  }

  Future<int> createBooking({
    required int userId,
    required String stationId,
    required String pointId,
    required DateTime start,
    required DateTime end,
  }) async {
    final res = await client.dio.post(
      '/api/bookings',
      data: {
        'user_id': userId,
        'station_id': stationId,
        'pointid': pointId,
        'starttime': _fmtTs(start),
        'endtime': _fmtTs(end),
      },
    );
    final data = res.data as Map<String, dynamic>;
    return int.parse(data['bookingId'].toString());
  }

  Future<List<MyBooking>> fetchMyBookings(int userId) async {
    final res = await client.dio.get(
      '/api/my_bookings',
      queryParameters: {'user_id': userId},
    );
    final data = res.data;
    if (data is! List) return [];
    return data.map<MyBooking>((e) {
      final m = e as Map<String, dynamic>;
      return MyBooking(
        bookingId: int.parse(m['bookingId'].toString()),
        stationId: (m['stationId'] ?? '').toString(),
        chargerId: (m['chargerId'] ?? '').toString(),
        stationName: (m['stationName'] ?? '').toString(),
        stationAddress: (m['stationAddress'] ?? '').toString(),
        start: _parseTs(m['starttime']),
        end: _parseTs(m['endtime']),
      );
    }).toList();
  }

  Future<ActiveBooking?> fetchActiveBooking({
    required int userId,
    required String pointId,
  }) async {
    final res = await client.dio.get(
      '/api/active_booking',
      queryParameters: {'user_id': userId, 'pointid': pointId},
    );
    final data = res.data;
    if (data is! Map || data.isEmpty) return null;
    return ActiveBooking(
      bookingId: int.parse(data['bookingId'].toString()),
      start: _parseTs(data['starttime']),
      end: _parseTs(data['endtime']),
    );
  }

  Future<void> cancelBooking(int bookingId) async {
    await client.dio.post(
      '/api/cancel_booking',
      data: {'booking_id': bookingId},
    );
  }

  DateTime _parseTs(dynamic v) {
    var s = (v ?? '').toString();
    if (s.contains(' ') && !s.contains('T')) {
      s = s.replaceFirst(' ', 'T');
    }
    if (RegExp(r"\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$").hasMatch(s)) {
      s = '${s}:00';
    }
    return DateTime.parse(s);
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
}
