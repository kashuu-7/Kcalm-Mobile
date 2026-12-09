import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/notification_service.dart';
import 'package:kcalm/services/tracking_service.dart';

class _Reply {
  const _Reply(this.body, [this.status = 200]);
  final Object? body;
  final int status;
}

class _QueueClient extends http.BaseClient {
  _QueueClient(this.replies);
  final List<_Reply> replies;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final r = replies.removeAt(0);
    return http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(r.body))), r.status, request: request);
  }
}

void main() {
  test('daily metrics and steps ranges use the backend query contract', () async {
    final client = _QueueClient([
      const _Reply({
        'items': [
          {'log_date': '2026-12-07', 'water_glasses': 6, 'fruit_veg_servings': 3, 'sleep_hours': 7.5},
        ],
      }),
      const _Reply({
        'items': [
          {'log_date': '2026-12-07', 'steps': 8120},
        ],
      }),
    ]);
    final service = TrackingService(ApiClient(TokenStore(), client: client));

    final metrics = await service.metricsRange(DateTime(2026, 12, 7), DateTime(2026, 12, 9));
    final steps = await service.stepsRange(DateTime(2026, 12, 7), DateTime(2026, 12, 9));

    expect(client.requests[0].url.path, '/api/v1/daily-metrics');
    expect(client.requests[0].url.queryParameters, {'from': '2026-12-07', 'to': '2026-12-09', 'limit': '31'});
    expect(client.requests[1].url.path, '/api/v1/steps');
    expect(client.requests[1].url.queryParameters['start_date'], '2026-12-07');
    expect(metrics.single['water_glasses'], 6);
    expect(steps, {'2026-12-07': 8120});
  });

  test('notifications still load when sync fails', () async {
    final client = _QueueClient([
      const _Reply({
        'error': {'code': 'INTERNAL', 'message': 'x', 'details': {}}
      }, 500),
      const _Reply({
        'items': [
          {'id': 'n1', 'kind': 'achievement', 'title': 'First recipe', 'message': 'Nice', 'read_at': null, 'created_at': '2026-12-09T10:00:00Z'},
        ],
        'total': 1,
        'unread_count': 1,
      }),
    ]);
    final service = NotificationService(ApiClient(TokenStore(), client: client));

    final page = await service.load();

    expect(client.requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/v1/notifications/sync',
      'GET /api/v1/notifications',
    ]);
    expect(page['unread_count'], 1);
  });
}
