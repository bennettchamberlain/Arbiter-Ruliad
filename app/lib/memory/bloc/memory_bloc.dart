import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_app/ui/fault.dart';
import 'package:ruliad_models/ruliad_models.dart';
import 'package:ruliad_repository/ruliad_repository.dart';

part 'memory_event.dart';
part 'memory_state.dart';

/// The memory page. Each timeline is a stream (the person, one Gmail,
/// a person, a thing). Events are whatever subscribed to that stream.
/// A note is not a connector, so it is merged onto the user timeline.
class MemoryBloc extends Bloc<MemoryEvent, MemoryState> {
  new({
    required MemoryRepository memory,
    required HealthRepository health,
    this.pageSize = 50,
  }) : _memory = memory,
       _health = health,
       super(const MemoryState()) {
    on<MemoryFetched>(_onFetched);
    on<MemoryRefreshed>(_onRefreshed);
    on<MemoryTimelineSelected>(_onSelected);
    on<MemoryNoteAdded>(_onNoteAdded);
  }

  final MemoryRepository _memory;
  final HealthRepository _health;
  final int pageSize;

  Future<void> _onFetched(MemoryFetched e, Emitter<MemoryState> emit) async {
    if (state.status == MemoryStatus.success) return;
    emit(state.copyWith(status: MemoryStatus.loading, busy: true));
    await _reload(emit);
  }

  Future<void> _onRefreshed(
    MemoryRefreshed e,
    Emitter<MemoryState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    await _reload(emit);
  }

  Future<void> _onSelected(
    MemoryTimelineSelected e,
    Emitter<MemoryState> emit,
  ) async {
    if (e.id == state.selectedId) return;
    emit(
      state.copyWith(
        selectedId: e.id,
        entries: const [],
        busy: true,
        clearError: true,
      ),
    );
    try {
      final entries = await _memory.entriesFor(
        timelineId: e.id,
        userTimelineId: userTimelineId(state.timelines),
        noteLimit: pageSize,
      );
      emit(
        state.copyWith(
          status: MemoryStatus.success,
          entries: entries,
          busy: false,
          clearError: true,
        ),
      );
    } on RuliadApiException catch (err) {
      emit(
        state.copyWith(
          status: MemoryStatus.failure,
          busy: false,
          error: err.shown,
        ),
      );
    } on Exception catch (err) {
      _health.rememberFault('memory', err);
      emit(
        state.copyWith(
          status: MemoryStatus.failure,
          busy: false,
          error: shownFault(err),
        ),
      );
    }
  }

  Future<void> _onNoteAdded(
    MemoryNoteAdded e,
    Emitter<MemoryState> emit,
  ) async {
    try {
      final item = await _memory.addNote(
        title: e.title,
        sourceId: e.sourceId,
        body: e.body,
        occurredAt: e.occurredAt,
      );
      final userId = userTimelineId(state.timelines);
      if (userId != null && state.selectedId != userId) {
        emit(
          state.copyWith(
            selectedId: userId,
            entries: const [],
            busy: true,
            clearError: true,
          ),
        );
        final entries = await _memory.userEntriesWithNotes(noteLimit: pageSize);
        emit(
          state.copyWith(
            status: MemoryStatus.success,
            entries: entries,
            busy: false,
            clearError: true,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: MemoryStatus.success,
          entries: _memory.mergeNote(state.entries, item),
          clearError: true,
        ),
      );
    } on RuliadApiException catch (err) {
      emit(state.copyWith(error: err.shown));
    }
  }

  Future<void> _reload(Emitter<MemoryState> emit) async {
    try {
      final desk = await _memory.loadDesk(
        preferSelectedId: state.selectedId,
        noteLimit: pageSize,
      );
      emit(
        state.copyWith(
          status: MemoryStatus.success,
          timelines: desk.timelines,
          selectedId: desk.selectedId,
          entries: desk.entries,
          library: desk.library,
          busy: false,
          clearError: true,
        ),
      );
    } on RuliadApiException catch (err) {
      emit(
        state.copyWith(
          status: MemoryStatus.failure,
          busy: false,
          error: err.shown,
        ),
      );
    } on Exception catch (err) {
      _health.rememberFault('memory', err);
      emit(
        state.copyWith(
          status: MemoryStatus.failure,
          busy: false,
          error: shownFault(err),
        ),
      );
    }
  }
}
