import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Jobs list / refresh. Blocs call this; it talks only to [RuliadApiClient].
class JobsRepository {
  JobsRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Future<List<JobRecord>> list({int limit = 200}) => _api.jobs(limit: limit);
}
