import 'dart:convert';

import 'package:ruliad_api/src/auth/password.dart';
import 'package:ruliad_api/src/auth/session_token.dart';
import 'package:ruliad_api/src/db.dart';

/// Server-side auth compounds. HTTP edge calls this; it talks to Gel +
/// password/session helpers — not the other way around.
class AuthRepository {
  /// Creates an auth repository over [db] with password and session helpers.
  new({
    required this.db,
    required Password password,
    required SessionToken tokens,
    required this.sessionTtl,
  }) : _password = password,
       _tokens = tokens;

  /// Napalm / Gel handle.
  final Db db;

  /// How long a fresh session token lives.
  final Duration sessionTtl;
  final Password _password;
  final SessionToken _tokens;

  /// Returns the session JSON map, or null when credentials are refused.
  Future<Map<String, dynamic>?> signIn({
    required String handle,
    required String password,
  }) async {
    final row = await db.service.querySingleJSON(
      r'''
      select assert_single((select LocalCredential {
        password_hash,
        person: { id, handle, display_name, email, is_superadmin, created_at,
                  disabled_at }
      } filter .person.handle = <str>$handle))
      ''',
      {'handle': handle},
    );
    final cred = jsonDecode(row) as Map<String, dynamic>?;
    // Same refusal for unknown handle and wrong password.
    if (cred == null ||
        !_password.verify(password, cred['password_hash'] as String)) {
      return null;
    }
    final person = cred['person'] as Map<String, dynamic>;
    if (person['disabled_at'] != null) return null;
    final expires = DateTime.now().toUtc().add(sessionTtl);
    person.remove('disabled_at');
    return {
      'token': _tokens.issue(person['id'] as String, expires),
      'expires_at': expires.toIso8601String(),
      'person': person,
    };
  }
}
