class BookingSlot {
  final DateTime start;
  final DateTime end;

  const BookingSlot({required this.start, required this.end});
}

class MyBooking {
  final int bookingId;
  final String stationId;
  final String chargerId;
  final String stationName;
  final String stationAddress;
  final DateTime start;
  final DateTime end;

  const MyBooking({
    required this.bookingId,
    required this.stationId,
    required this.chargerId,
    required this.stationName,
    required this.stationAddress,
    required this.start,
    required this.end,
  });
}

class ActiveBooking {
  final int bookingId;
  final DateTime start;
  final DateTime end;

  const ActiveBooking({
    required this.bookingId,
    required this.start,
    required this.end,
  });
}
