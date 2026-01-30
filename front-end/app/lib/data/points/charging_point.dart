class ChargingPoint {
  final String providerName;
  final String pointId;
  final double lon;
  final double lat;
  final String status; // available/offline/malfunction
  final int cap; // kW
  final String? stationId;
  final String? stationName;
  final String? stationAddress;
  final double? kwhPrice;
  final String? reservationEndTime;
  final String? nextBookingStart;
  final String? nextBookingEnd;
  final bool myActiveBooking;
  final int? myBookingId;
  final String? myBookingStart;
  final String? myBookingEnd;

  const ChargingPoint({
    required this.providerName,
    required this.pointId,
    required this.lon,
    required this.lat,
    required this.status,
    required this.cap,
    this.stationId,
    this.stationName,
    this.stationAddress,
    this.kwhPrice,
    this.reservationEndTime,
    this.nextBookingStart,
    this.nextBookingEnd,
    this.myActiveBooking = false,
    this.myBookingId,
    this.myBookingStart,
    this.myBookingEnd,
  });

  bool get isAvailable => status.toLowerCase() == 'available';
}
