import '../core/api_client.dart';

/// Authenticated tracking and progress endpoints implemented by the API.
class TrackingService {
  TrackingService(this.api);
  final ApiClient api;

  static String day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>?> _getOptional(String path) async {
    try {
      final value = await api.get(path);
      return value is Map ? Map<String, dynamic>.from(value) : null;
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> metrics(DateTime date) =>
      _getOptional('/daily-metrics/${day(date)}');
  Future<Map<String, dynamic>?> steps(DateTime date) =>
      _getOptional('/steps/${day(date)}');

  Future<Map<String, dynamic>> saveMetrics(DateTime date,
      {int? water, double? veg, double? sleep}) async {
    final body = <String, dynamic>{
      if (water != null) 'water_glasses': water,
      if (veg != null) 'fruit_veg_servings': veg,
      if (sleep != null) 'sleep_hours': sleep,
    };
    final value = await api.put('/daily-metrics/${day(date)}', body: body);
    return Map<String, dynamic>.from(value as Map);
  }

  Future<Map<String, dynamic>> saveSteps(DateTime date, int value) async {
    final result = await api.put('/steps/${day(date)}', body: {'steps': value});
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> saveWeight(DateTime date, double value) async {
    final result =
        await api.put('/weight-logs/${day(date)}', body: {'weight_kg': value});
    return Map<String, dynamic>.from(result as Map);
  }

  Future<List<Map<String, dynamic>>> intake(DateTime from, DateTime to) async {
    final result = await api
        .get('/nutrition/intake', query: {'from': day(from), 'to': day(to)});
    return (result as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> insights(DateTime from, DateTime to) async {
    final result = await api.get('/insights',
        query: {'start_date': day(from), 'end_date': day(to)});
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> weightHistory(DateTime from, DateTime to) async {
    final result = await api.get('/weight-logs',
        query: {'start_date': day(from), 'end_date': day(to)});
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> achievements() async =>
      Map<String, dynamic>.from(await api.get('/achievements') as Map);

  Future<List<Map<String, dynamic>>> micronutrientTargets() async {
    final result = await api.get('/nutrition/micronutrients') as Map;
    return (result['micronutrients'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> micronutrientActuals(DateTime date) async {
    final result = await api.get('/nutrition/micronutrients/actual',
        query: {'date': day(date)}) as Map;
    return (result['micronutrients'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> habits(DateTime date) async {
    final result = await api.get('/habits', query: {'date': day(date)}) as Map;
    return (result['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> habitHistory(
      String id, DateTime from, DateTime to) async {
    final result = await api.get('/habits/${Uri.encodeComponent(id)}/history',
        query: {'start_date': day(from), 'end_date': day(to)}) as Map;
    return (result['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
