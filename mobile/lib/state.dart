import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'tsd.dart';
import 'wag5.dart';

class AppState extends ChangeNotifier {
  late final api = AppApi();
  final _storedSession = LocalSession();
  late final repository = TsdRepository(api);
  late final _preferences = SharedPreferencesAsync();

  bool starting = true, syncing = false, offline = false;
  String locale = 'en';
  Session? session;
  List<TsdEntry> entries = const [];
  TsdSearch search = TsdSearch(const []);
  Wag5Book? wag5;
  bool syncingWag5 = false, wag5DownloadFailed = false;
  Future<void>? _sync;

  Future<void> initialize() async {
    final minimumSplash = Future<void>.delayed(
      const Duration(milliseconds: 850),
    );
    try {
      final preferred = await _preferences.getString('language');
      locale = preferred == 'hi' ? 'hi' : 'en';
      session = await _storedSession.load();
      if (session != null) await _restoreContent(session!.token);
    } catch (error) {
      debugPrint('Stored state unavailable: ${error.runtimeType}');
    }
    await minimumSplash;
    starting = false;
    notifyListeners();
    if (session != null) unawaited(refresh());
  }

  Future<void> changeLocale(String next) async {
    if (next == locale) return;
    locale = next;
    notifyListeners();
    await _preferences.setString('language', next);
  }

  String label(String en, String hi) => localized(locale, en, hi);

  Future<void> signIn(String email, String password) async {
    final authenticated = await api.signIn(email, password);
    await _storedSession.save(authenticated);
    session = authenticated;
    try {
      await _restoreContent(authenticated.token);
    } catch (error) {
      debugPrint('TSD cache unavailable: ${error.runtimeType}');
    }
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> updateProfile(String name, String cmsId) async {
    final current = session;
    if (current == null) return;
    final account = await api.profile(current.token, name, cmsId);
    final updated = Session(account, current.token, current.expiresAt);
    await _storedSession.save(updated);
    session = updated;
    notifyListeners();
  }

  Future<void> logout() async {
    final current = session;
    await _clearSession();
    if (current != null) unawaited(_revoke(current.token));
  }

  Future<void> _revoke(String token) async {
    try {
      await api.logout(token).timeout(const Duration(seconds: 4));
    } catch (_) {
      // Local sign-out still works in airplane mode.
    }
  }

  Future<void> _clearSession() async {
    await _storedSession.clear();
    session = null;
    entries = const [];
    search = TsdSearch(const []);
    wag5 = null;
    syncingWag5 = false;
    wag5DownloadFailed = false;
    offline = false;
    notifyListeners();
  }

  Future<void> refresh() {
    if (session == null) return Future.value();
    final active = _sync;
    if (active != null) return active;
    final pending = _refresh();
    _sync = pending;
    return pending;
  }

  Future<void> _refresh() async {
    final current = session;
    Future<void>? bookSync;
    try {
      if (current == null) return;
      if (current.expired) {
        await _clearSession();
        return;
      }
      syncing = true;
      notifyListeners();
      bookSync = _refreshWag5(current.token);
      final changed = await repository.sync(current.token);
      if (session?.token != current.token) return;
      if (changed || entries.isEmpty) await _readCache(current.token);
      offline = false;
    } on ApiFailure catch (error) {
      if (session?.token != current?.token) return;
      if (error.status == 401) {
        await _clearSession();
      } else {
        offline = true;
      }
    } catch (error) {
      if (session?.token != current?.token) return;
      offline = true;
      debugPrint('TSD refresh deferred: ${error.runtimeType}');
    } finally {
      await bookSync;
      _sync = null;
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> _restoreContent(String token) async {
    await Future.wait([_readCache(token), _readWag5Cache(token)]);
  }

  Future<void> _readWag5Cache(String token) async {
    final cached = await repository.cachedWag5();
    if (session?.token == token) wag5 = cached;
  }

  Future<void> _refreshWag5(String token) async {
    syncingWag5 = true;
    wag5DownloadFailed = false;
    notifyListeners();
    try {
      final downloaded = await repository.syncWag5(
        token,
        hasBook: wag5 != null,
      );
      if (session?.token == token && downloaded != null) wag5 = downloaded;
    } catch (error) {
      if (session?.token == token) wag5DownloadFailed = true;
      debugPrint('WAG5 refresh deferred: ${error.runtimeType}');
    } finally {
      if (session?.token == token) {
        syncingWag5 = false;
        notifyListeners();
      }
    }
  }

  Future<void> _readCache(String token) async {
    final cached = await repository.catalog();
    if (session?.token != token) return;
    entries = cached.entries;
    search = cached.search;
  }

  String errorMessage(Object error) {
    final code = error is ApiFailure ? error.code : 'network_error';
    return switch (code) {
      'invalid_credentials' => label(
        'Email or password is incorrect.',
        'ईमेल या पासवर्ड गलत है।',
      ),
      'too_many_requests' => label(
        'Too many attempts. Try again later.',
        'बहुत ज़्यादा प्रयास हुए। कुछ देर बाद फिर कोशिश करें।',
      ),
      'api_not_configured' => label(
        'The server address is missing.',
        'सर्वर का पता उपलब्ध नहीं है।',
      ),
      _ => label(
        'Could not connect. Check your connection and try again.',
        'कनेक्शन नहीं हो सका। इंटरनेट जाँचकर फिर कोशिश करें।',
      ),
    };
  }
}
