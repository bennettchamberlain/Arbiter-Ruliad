import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Auth use-cases. Blocs call this; it talks only to [RuliadApiClient].
class AuthRepository {
  AuthRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Future<Session> signIn({
    required String handle,
    required String password,
  }) =>
      _api.signIn(handle: handle, password: password);

  Future<Person> me() => _api.me();
}
