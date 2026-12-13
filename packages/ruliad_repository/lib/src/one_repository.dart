import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// One connectors + chat tool catalog compounds for the tools surface.
class OneRepository {
  OneRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Uri get baseUrl => _api.baseUrl;

  Future<ChatCatalog> chatTools() => _api.chatTools();

  Future<OneConnectorPage> connectors() => _api.oneConnectors();

  Future<OneConnectResult> account(String platform, {required bool syncing}) =>
      _api.oneAccount(platform, syncing: syncing);

  Future<List<String>> sync({List<String>? platforms}) =>
      _api.oneSync(platforms: platforms);

  /// Catalog + connectors in one desk load for the tools page.
  Future<({ChatCatalog? catalog, OneConnectorPage? directory})> loadDesk() async {
    ChatCatalog? catalog;
    OneConnectorPage? directory;
    try {
      catalog = await _api.chatTools();
    } on Exception {
      catalog = null;
    }
    try {
      directory = await _api.oneConnectors();
    } on Exception {
      directory = null;
    }
    return (catalog: catalog, directory: directory);
  }
}
