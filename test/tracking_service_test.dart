import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/tracking_service.dart';

class _QueueClient extends http.BaseClient {
  _QueueClient(this.responses);
  final List<String> responses;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(
        Stream.value(utf8.encode(responses.removeAt(0))), 200,
        request: request);
  }
}

void main() {
  test('saves daily metrics with only the supplied backend fields', () async {
    final client = _QueueClient(['{}']);
    final service = TrackingService(ApiClient(TokenStore(), client: client));

    await service.saveMetrics(DateTime(2026, 12, 4), water: 5);

    final request = client.requests.single as http.Request;
    expect(request.method, 'PUT');
    expect(request.url.path, endsWith('/daily-metrics/2026-12-04'));
    expect(jsonDecode(request.body), {'water_glasses': 5});
  });

  test('loads intake using the API from and to date query contract', () async {
    final client = _QueueClient(['[]']);
    final service = TrackingService(ApiClient(TokenStore(), client: client));

    expect(await service.intake(DateTime(2026, 12, 1), DateTime(2026, 12, 4)),
        isEmpty);
    expect(client.requests.single.url.queryParameters, {
      'from': '2026-12-01',
      'to': '2026-12-04',
    });
  });
}
