import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Auth use-cases. Blocs call this; it talks only to [RuliadApiClient].
class AuthRepository {
  AuthRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Uri get baseUrl => _api.baseUrl;

  set baseUrl(Uri value) => _api.baseUrl = value;

  Future<Session> signIn({
    required String handle,
    required String password,
  }) =>
      _api.signIn(handle: handle, password: password);

  /// Point the client at [baseUrl] then sign in (app bootstrap).
  Future<Session> signInAt({
    required Uri baseUrl,
    required String handle,
    required String password,
  }) {
    _api.baseUrl = baseUrl;
    return signIn(handle: handle, password: password);
  }

  Future<Person> me() => _api.me();
}
