import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/grocery_service.dart';

class _QueueClient extends http.BaseClient {
  _QueueClient(this.replies);
  final List<Object> replies;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(replies.removeAt(0)))), 200, request: request);
  }
}

void main() {
  test('finds the active list of a "generated" weekly plan (backend never says "active" for weeks)', () async {
    final client = _QueueClient([
      {
        'items': [
          {'weekly_plan_id': 'week-1', 'start_date': '2000-01-01', 'end_date': '2999-12-31', 'status': 'generated'},
        ],
      },
      {
        'items': [
          {'grocery_list_id': 'old', 'weekly_plan_id': 'week-1', 'generated_at': '2026-01-01T00:00:00Z'},
          {'grocery_list_id': 'list-1', 'weekly_plan_id': 'week-1', 'generated_at': '2026-02-01T00:00:00Z'},
        ],
      },
      {'grocery_list_id': 'list-1', 'items': []},
    ]);
    final service = GroceryService(ApiClient(TokenStore(), client: client));

    final list = await service.loadActive();

    expect(list?['grocery_list_id'], 'list-1'); // sabse nayi list
    expect(client.requests.last.url.path, '/api/v1/grocery-lists/list-1');
    expect(client.requests.where((r) => r.method == 'POST'), isEmpty); // kuch naya nahi banaya
  });
}
