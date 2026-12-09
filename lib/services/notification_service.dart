import '../core/api_client.dart';

class NotificationService {
  NotificationService(this.api);
  final ApiClient api;

  /// Naye earned achievements ki notifications banwao (dobara chalane se duplicate nahi banti),
  /// phir list lao. Sync fail ho to bhi list dikhti hai.
  Future<Map<String, dynamic>> load() async {
    try {
      await api.post('/notifications/sync');
    } on ApiException catch (e) {
      if (e.status == 401) rethrow;
    }
    return Map<String, dynamic>.from(
        await api.get('/notifications', query: {'limit': '50'}) as Map);
  }

  Future<Map<String, dynamic>> markRead(String id) async =>
      Map<String, dynamic>.from(await api
          .patch('/notifications/${Uri.encodeComponent(id)}/read') as Map);
}
