import '../api/api_client.dart';

class CompleteSessionResult {
  final int sessionId;
  final int transactionId;

  const CompleteSessionResult({
    required this.sessionId,
    required this.transactionId,
  });
}

class ChargingApi {
  final ApiClient client;

  ChargingApi(this.client);

  Future<void> reserve({
    required String pointId,
    int minutes = 30,
  }) async {
    await client.dio.post('/api/reserve/$pointId/$minutes');
  }

  Future<void> updatePointStatus({
    required String pointId,
    required String status,
  }) async {
    await client.dio.post(
      '/api/updpoint/$pointId',
      data: {'status': status},
    );
  }

  Future<CompleteSessionResult> completeSession({
    required int userId,
    required String stationId,
    required String pointId,
    required String starttime,
    required String endtime,
    required double totalkwh,
    required double kwhprice,
    required double amount,
    required int startsoc,
    required int endsoc,
    required String paymentMethod,
    required String paymentStatus,
    required String status,
    String? stopReason,
  }) async {
    final res = await client.dio.post(
      '/api/complete_session',
      data: {
        'user_id': userId,
        'station_id': stationId,
        'pointid': pointId,
        'starttime': starttime,
        'endtime': endtime,
        'totalkwh': totalkwh,
        'kwhprice': kwhprice,
        'amount': amount,
        'startsoc': startsoc,
        'endsoc': endsoc,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
        'status': status,
        if (stopReason != null) 'stop_reason': stopReason,
      },
    );

    final data = res.data as Map<String, dynamic>;
    return CompleteSessionResult(
      sessionId: int.parse(data['sessionId'].toString()),
      transactionId: int.parse(data['transactionId'].toString()),
    );
  }

  Future<void> submitRating({
    required int userId,
    required String stationId,
    required String pointId,
    required int rating,
    String? comment,
  }) async {
    await client.dio.post(
      '/api/ratings',
      data: {
        'user_id': userId,
        'station_id': stationId,
        'pointid': pointId,
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment,
      },
    );
  }
}
