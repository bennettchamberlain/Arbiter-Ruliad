import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_models/ruliad_models.dart';

/// Memory / timeline compounds. Multiple API calls become one repository
/// method so the bloc stays event → state.
class MemoryRepository {
  MemoryRepository({required RuliadApiClient api}) : _api = api;

  final RuliadApiClient _api;

  /// Timelines, selected stream entries, and library shelf in one load.
  Future<MemoryDesk> loadDesk({
    String? preferSelectedId,
    int noteLimit = 50,
  }) async {
    final view = await _api.userTimeline();
    final timelines = _ordered(_merge(view, await _api.timelines()));
    final userId = view.timeline?.id ?? userTimelineId(timelines);
    final selected =
        preferSelectedId != null &&
            timelines.any((t) => t.id == preferSelectedId)
        ? preferSelectedId
        : userId;
    final entries = selected == null || selected == userId
        ? _withNotes(view.entries, await _api.memoryFeed(limit: noteLimit))
        : await _api.timelineFeed(selected);
    return MemoryDesk(
      timelines: timelines,
      selectedId: selected,
      entries: entries,
      library: await _shelf(),
      userTimelineId: userId,
    );
  }

  Future<List<TimelineEntry>> entriesFor({
    required String timelineId,
    required String? userTimelineId,
    int noteLimit = 50,
  }) async {
    if (timelineId == userTimelineId) {
      final view = await _api.userTimeline();
      final notes = await _api.memoryFeed(limit: noteLimit);
      return _withNotes(view.entries, notes);
    }
    return _api.timelineFeed(timelineId);
  }

  Future<MemoryItem> addNote({
    required String title,
    required String sourceId,
    String? body,
    DateTime? occurredAt,
  }) =>
      _api.memoryUpsert(
        MemoryUpsert(
          kind: 'note',
          title: title,
          body: body,
          occurredAt: occurredAt ?? DateTime.now().toUtc(),
          source: 'manual',
          sourceId: sourceId,
        ),
      );

  /// After a note: reload the user stream with notes merged.
  Future<List<TimelineEntry>> userEntriesWithNotes({int noteLimit = 50}) async {
    final view = await _api.userTimeline();
    final notes = await _api.memoryFeed(limit: noteLimit);
    return _withNotes(view.entries, notes);
  }

  /// Merge a newly written note into an existing entry list.
  List<TimelineEntry> mergeNote(
    List<TimelineEntry> entries,
    MemoryItem item,
  ) =>
      _withNotes(entries, [item]);

  Future<LibraryView> _shelf() async {
    try {
      return await _api.library();
    } on RuliadApiException {
      return LibraryView.empty;
    } on Exception {
      return LibraryView.empty;
    }
  }
}

/// Snapshot for the memory page after a desk load.
class MemoryDesk {
  const MemoryDesk({
    required this.timelines,
    required this.selectedId,
    required this.entries,
    required this.library,
    required this.userTimelineId,
  });

  final List<TimelineInfo> timelines;
  final String? selectedId;
  final List<TimelineEntry> entries;
  final LibraryView library;
  final String? userTimelineId;
}

String? userTimelineId(List<TimelineInfo> timelines) {
  for (final timeline in timelines) {
    if (timeline.kind == 'user' || timeline.key == 'user') return timeline.id;
  }
  return null;
}

List<TimelineInfo> _merge(UserTimelineView view, List<TimelineInfo> rows) {
  final timeline = view.timeline;
  if (timeline == null || rows.any((row) => row.id == timeline.id)) {
    return rows;
  }
  return [timeline, ...rows];
}

List<TimelineInfo> _ordered(List<TimelineInfo> rows) {
  return [...rows]..sort((a, b) {
    final rank = _rank(a.kind).compareTo(_rank(b.kind));
    if (rank != 0) return rank;
    return a.name.compareTo(b.name);
  });
}

int _rank(String kind) => switch (kind) {
  'user' => 0,
  'connection' => 1,
  'person' => 2,
  'entity' => 3,
  _ => 4,
};

/// Notes are not connector events, so they only exist on the user stream.
List<TimelineEntry> _withNotes(
  List<TimelineEntry> events,
  List<MemoryItem> items,
) {
  final ids = events.map((entry) => entry.id).toSet();
  final merged = [
    ...events,
    for (final item in items)
      if (item.kind == 'note' && !ids.contains(item.id))
        TimelineEntry(
          id: item.id,
          kind: 'note',
          title: item.title,
          body: item.body,
          startedAt: item.occurredAt,
          endedAt: item.occurredAt,
          source: item.source,
        ),
  ]..sort((a, b) => b.endedAt.compareTo(a.endedAt));
  return merged;
}
