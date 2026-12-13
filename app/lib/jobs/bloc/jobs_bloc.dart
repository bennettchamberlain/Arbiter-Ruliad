import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_app/ui/fault.dart';
import 'package:ruliad_models/ruliad_models.dart';
import 'package:ruliad_repository/ruliad_repository.dart';

part 'jobs_event.dart';
part 'jobs_state.dart';

/// The caller's `JobRecord`s, optionally filtered by state.
class JobsBloc extends Bloc<JobsEvent, JobsState> {
  new({required JobsRepository jobs, required HealthRepository health})
      : _jobs = jobs,
        _health = health,
        super(const JobsState()) {
    on<JobsFetched>(_onFetched);
    on<JobsRefreshed>(_onRefreshed);
    on<JobsFilterChanged>(_onFilterChanged);
  }

  final JobsRepository _jobs;
  final HealthRepository _health;

  Future<void> _onFetched(JobsFetched e, Emitter<JobsState> emit) async {
    if (state.status == JobsStatus.success) return;
    emit(state.copyWith(status: JobsStatus.loading));
    await _load(emit);
  }

  Future<void> _onRefreshed(JobsRefreshed e, Emitter<JobsState> emit) async {
    emit(state.copyWith(refreshing: true));
    await _load(emit);
  }

  Future<void> _onFilterChanged(
    JobsFilterChanged e,
    Emitter<JobsState> emit,
  ) async {
    emit(state.copyWith(filter: e.states));
  }

  Future<void> _load(Emitter<JobsState> emit) async {
    try {
      final jobs = await _jobs.list(limit: 200);
      emit(
        state.copyWith(
          status: JobsStatus.success,
          jobs: jobs,
          refreshing: false,
          clearError: true,
        ),
      );
    } on RuliadApiException catch (err) {
      emit(
        state.copyWith(
          status: JobsStatus.failure,
          refreshing: false,
          error: err.shown,
        ),
      );
    } on Exception catch (err) {
      _health.rememberFault('jobs', err);
      emit(
        state.copyWith(
          status: JobsStatus.failure,
          refreshing: false,
          error: shownFault(err),
        ),
      );
    }
  }
}
