import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Voice sidecar control. Blocs/cubits call this; it talks to the API client.
class VoiceRepository {
  VoiceRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Future<VoiceStatus> status() => _api.voiceStatus();

  Future<VoiceStatus> start() => _api.voiceStart();

  Future<VoiceStatus> stop() => _api.voiceStop();

  Future<Map<String, dynamic>> say(String text, {bool interrupt = false}) =>
      _api.voiceSay(text, interrupt: interrupt);

  Future<Map<String, dynamic>> ask(String text) => _api.voiceAsk(text);
}
