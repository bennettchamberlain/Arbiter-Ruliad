import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Chat sessions, messages, streaming send, and related compounds.
class ChatRepository {
  ChatRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  Future<List<ChatSession>> sessions() => _api.chatSessions();

  Future<ChatSession> create({String? title}) => _api.chatCreate(title: title);

  Future<void> delete(String sessionId) => _api.chatDelete(sessionId);

  Future<ChatSession> rename(String sessionId, String title) =>
      _api.chatRename(sessionId, title);

  Future<ChatSession> close(String sessionId) => _api.chatClose(sessionId);

  Future<List<ChatMessage>> messages(String sessionId) =>
      _api.chatMessages(sessionId);

  Future<ChatMessage> steer(String sessionId, String content) =>
      _api.chatSteer(sessionId, content);

  Stream<ChatStreamEvent> send(
    String sessionId,
    String content, {
    String? provider,
    String? screen,
  }) =>
      _api.chatSend(
        sessionId,
        content,
        provider: provider,
        screen: screen,
      );

  /// Fork then load the new session's messages.
  Future<({ChatSession session, List<ChatMessage> messages})> fork(
    String sessionId, {
    required String messageId,
    String? selection,
  }) async {
    final session = await _api.chatFork(
      sessionId,
      messageId: messageId,
      selection: selection,
    );
    final messages = await _api.chatMessages(session.id);
    return (session: session, messages: messages);
  }

  Future<Document> documentCreate({
    required String body,
    String? title,
    String? sessionId,
    String? messageId,
  }) =>
      _api.documentCreate(
        body: body,
        title: title,
        sessionId: sessionId,
        messageId: messageId,
      );

  Future<Document> documentAppend(
    String documentId, {
    required String text,
    String? sessionId,
    String? messageId,
  }) =>
      _api.documentAppend(
        documentId,
        text: text,
        sessionId: sessionId,
        messageId: messageId,
      );

  /// Timeline entries for the chat rail; falls back to session-derived rows.
  Future<List<TimelineEntry>> entriesFor(List<ChatSession> sessions) async {
    try {
      final entries = (await _api.userTimeline()).entries;
      if (entries.isNotEmpty || sessions.isEmpty) return entries;
    } on Exception {
      // Fall through to the chats we already have.
    }
    return [
      for (final session in sessions)
        TimelineEntry.fromSession(
          sessionId: session.id,
          createdAt: session.createdAt,
          title: session.title,
          topics: session.topics,
          firstMessageAt: session.firstMessageAt,
          lastMessageAt: session.lastMessageAt,
        ),
    ];
  }

  /// Close + prefer fresh timeline entries for the rail.
  Future<({ChatSession session, List<TimelineEntry>? entries})> closeWithRail(
    String sessionId,
  ) async {
    final updated = await _api.chatClose(sessionId);
    try {
      return (session: updated, entries: (await _api.userTimeline()).entries);
    } on Exception {
      return (session: updated, entries: null);
    }
  }
}
