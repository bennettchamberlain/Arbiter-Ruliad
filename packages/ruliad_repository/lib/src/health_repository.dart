import 'dart:async';

import 'package:ruliad_api_client/ruliad_api_client.dart';

/// Server + cloud-plane health as reported by `GET /health`, plus
/// client-side fault reporting that is not already an API error.
class HealthRepository {
  HealthRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Future<Map<String, dynamic>> health() => _api.health();

  /// Unexpected client failures (not [RuliadApiException]).
  void rememberFault(String action, Object error) {
    if (error is RuliadApiException) return;
    unawaited(_api.reportFault(action: action, detail: '$error'));
  }
}
