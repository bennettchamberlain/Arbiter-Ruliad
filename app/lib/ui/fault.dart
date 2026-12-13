import 'dart:async';

import 'package:ruliad_api_client/ruliad_api_client.dart';

const friendlyFailure = 'Something went wrong. Try again.';

/// The line to show. API errors keep their short message and reference.
/// Anything else stays off the screen; the raw text is reported instead.
String shownFault(Object error) {
  if (error is RuliadApiException) return error.shown;
  return friendlyFailure;
}

/// Saves a client-side failure. API errors are already stored on the server.
void rememberFault(RuliadApiClient api, String action, Object error) {
  if (error is RuliadApiException) return;
  unawaited(api.reportFault(action: action, detail: '$error'));
}
