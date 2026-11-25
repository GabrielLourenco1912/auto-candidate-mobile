import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'client.dart';
import 'models.dart';

class SessionController extends ChangeNotifier {
  SessionController(this.client, this.storage);

  final ApiClient client;
  final FlutterSecureStorage storage;

  SessionTokens? _session;
  Future<SessionTokens>? _refreshInFlight;
  int _generation = 0;
  bool _signingOut = false;
  bool restoring = true;
  String? restoreError;

  bool get signedIn => _session != null;
  String? get subject => _session?.subject;
  String get _storageKey => 'prumo.refresh.${client.baseUrl}';

  Future<void> restore() async {
    restoring = true;
    restoreError = null;
    notifyListeners();
    try {
      final refresh = await storage.read(key: _storageKey);
      if (refresh != null) _session = await _exchange(refresh);
    } on ApiException catch (error) {
      if (error.status == 401) {
        await storage.delete(key: _storageKey);
      } else {
        restoreError = error.message;
      }
    } catch (error) {
      restoreError = errorMessage(error);
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> forgetSession() async {
    await storage.delete(key: _storageKey);
    restoreError = null;
    notifyListeners();
  }

  Future<Challenge> login(String email, String password) =>
      _challenge('login', {'email': email, 'password': password});

  Future<Challenge> register(String name, String email, String password) =>
      _challenge('register', {
        'name': name,
        'email': email,
        'password': password,
      });

  Future<Challenge> forgotPassword(String email) =>
      _challenge('forgot-password', {'email': email});

  Future<Challenge> _challenge(String route, Json body) async =>
      Challenge.fromJson(
        await client.json('POST', '/api/auth/$route', body: body) as Json,
      );

  Future<void> verify(Challenge challenge, String code) async {
    _session = await _tokens('challenge/verify', {
      'challengeId': challenge.id,
      'code': code,
    });
    _generation++;
    notifyListeners();
  }

  Future<void> resetPassword(
    Challenge challenge,
    String code,
    String password,
  ) async {
    await client.json(
      'POST',
      '/api/auth/reset-password',
      body: {
        'challengeId': challenge.id,
        'code': code,
        'newPassword': password,
      },
    );
  }

  Future<SessionTokens> _tokens(String endpoint, Json body) async {
    final data =
        await client.json('POST', '/api/auth/$endpoint', body: body) as Json;
    final session = SessionTokens.fromJson(data);
    await storage.write(key: _storageKey, value: session.refresh);
    return session;
  }

  Future<SessionTokens> _exchange(String refresh) =>
      _tokens('refresh', {'refreshToken': refresh});

  Future<void> logout() async {
    if (_signingOut) return;
    _signingOut = true;
    try {
      // Wait for a rotation already in progress to revoke the newest token.
      final pending = _refreshInFlight;
      if (pending != null) {
        try {
          await pending;
        } on ApiException {
          // The current token can already have been revoked at the server.
        }
      }
      final session = _session;
      if (session != null) {
        await client.json(
          'POST',
          '/api/auth/logout',
          body: {'refreshToken': session.refresh},
        );
      }
    } finally {
      try {
        await _expire();
      } finally {
        _signingOut = false;
      }
    }
  }

  Future<void> _expire() async {
    _session = null;
    _generation++;
    try {
      await storage.delete(key: _storageKey);
    } finally {
      notifyListeners();
    }
  }

  Future<SessionTokens> _refresh(SessionTokens previous, int generation) async {
    _checkSession(generation);
    final current = _session!;
    if (current.access != previous.access) return current;
    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final next = _rotate(current);
    _refreshInFlight = next;
    try {
      return await next;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<SessionTokens> _rotate(SessionTokens current) async {
    try {
      final next = await _exchange(current.refresh);
      _session = next;
      return next;
    } on ApiException catch (error) {
      if (error.status == 401 && !_signingOut) await _expire();
      rethrow;
    }
  }

  void _checkSession(int generation) {
    if (_session == null || _signingOut || _generation != generation) {
      throw const ApiException('Entre novamente para continuar.', 401);
    }
  }

  Future<T> _authorized<T>(Future<T> Function(String token) request) async {
    final generation = _generation;
    _checkSession(generation);
    var session = _session!;
    if (!session.expiresAt.isAfter(
      DateTime.now().add(const Duration(seconds: 10)),
    )) {
      session = await _refresh(session, generation);
    }
    _checkSession(generation);
    try {
      final result = await request(session.access);
      _checkSession(generation);
      return result;
    } on ApiException catch (error) {
      if (error.status != 401) rethrow;
      final next = await _refresh(session, generation);
      _checkSession(generation);
      final result = await request(next.access);
      _checkSession(generation);
      return result;
    }
  }

  Future<Object?> json(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) => _authorized(
    (token) =>
        client.json(method, path, body: body, query: query, token: token),
  );

  Future<Uint8List> pdf(String path) =>
      _authorized((token) => client.pdf(path, token: token));

  Future<void> uploadPdf(
    String method,
    String path,
    Json metadata,
    Uint8List bytes,
  ) => _authorized(
    (token) => client.uploadPdf(method, path, metadata, bytes, token: token),
  );
}
