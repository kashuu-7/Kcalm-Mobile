import '../core/api_client.dart';

class NotificationService {
  NotificationService(this.api);
  final ApiClient api;

  Future<Map<String, dynamic>> load() async {
    await api.post('/notifications/sync');
    return Map<String, dynamic>.from(await api.get('/notifications') as Map);
  }

  Future<Map<String, dynamic>> markRead(String id) async =>
      Map<String, dynamic>.from(await api
          .patch('/notifications/${Uri.encodeComponent(id)}/read') as Map);
}
