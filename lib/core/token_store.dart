import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Login tokens phone ki secure storage me (Android Keystore / iOS Keychain).
/// shared_preferences me tokens kabhi mat rakhna, wo plain text hoti hai.
class TokenStore {
  TokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _kAccess = 'kcalm.access';
  static const _kRefresh = 'kcalm.refresh';

  String? _access;
  String? _refresh;
  bool _loaded = false;

  String? get access => _access;
  String? get refresh => _refresh;
  bool get hasSession => _refresh != null && _refresh!.isNotEmpty;

  Future<void> load() async {
    if (_loaded) return;
    try {
      _access = await _storage.read(key: _kAccess);
      _refresh = await _storage.read(key: _kRefresh);
    } catch (_) {
      _access = null;
      _refresh = null;
    }
    _loaded = true;
  }

  Future<void> save({required String access, required String refresh}) async {
    _access = access;
    _refresh = refresh;
    _loaded = true;
    try {
      await _storage.write(key: _kAccess, value: access);
      await _storage.write(key: _kRefresh, value: refresh);
    } catch (_) {
      // Storage na likh saka to bhi is session me app chalti rahegi (memory me token hai)
    }
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    try {
      await _storage.delete(key: _kAccess);
      await _storage.delete(key: _kRefresh);
    } catch (_) {}
  }
}
