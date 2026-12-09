/// Backend ka address. Production Render par chalta hai.
class ApiConfig {
  /// Doosra server chahiye to: flutter run --dart-define=API_BASE=https://...
  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://kcalm-mbsw.onrender.com/api/v1',
  );

  static const Duration timeout = Duration(seconds: 75);

  /// My Kitchen ka backend abhi production par deploy nahi hua.
  /// Jab tak ye "on" na ho, app kitchen ki koi request nahi bhejti
  /// (shopping list purane tareeqe se chalti hai).
  /// Local/staging backend par test:
  ///   flutter run --dart-define=API_BASE=http://10.0.2.2:8001/api/v1 --dart-define=KITCHEN_API=on
  static const bool kitchenApi =
      String.fromEnvironment('KITCHEN_API', defaultValue: 'off') == 'on';
}
