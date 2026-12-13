import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_app/jobs/jobs.dart';
import 'package:ruliad_models/ruliad_models.dart';
import 'package:ruliad_repository/ruliad_repository.dart';

class _MockApi extends Mock implements RuliadApiClient;

JobRecord _job(String id, JobState state) => JobRecord(
  id: id,
  name: 'embed',
  state: state,
  createdAt: DateTime.utc(2026, 10, 27),
);

void main() {
  late _MockApi api;
  setUp(() => api = _MockApi());

  JobsBloc buildBloc() => JobsBloc(
        jobs: JobsRepository(api: api),
        health: HealthRepository(api: api),
      );

  group('JobsBloc', () {
    blocTest<JobsBloc, JobsState>(
      'fetches all states by default',
      setUp: () {
        when(() => api.jobs(limit: 200))
            .thenAnswer((_) async => [_job('1', JobState.created)]);
      },
      build: buildBloc,
      act: (b) => b.add(const JobsFetched()),
      expect: () => [
        const JobsState(status: JobsStatus.loading),
        isA<JobsState>()
            .having((s) => s.status, 'status', JobsStatus.success)
            .having((s) => s.jobs.length, 'jobs', 1),
      ],
    );

    blocTest<JobsBloc, JobsState>(
      'a filter keeps the jobs already loaded',
      setUp: () {
        when(() => api.jobs(limit: 200)).thenAnswer(
          (_) async => [
            _job('1', JobState.created),
            _job('2', JobState.failed),
          ],
        );
      },
      build: buildBloc,
      act: (b) async {
        b.add(const JobsFetched());
        await b.stream.firstWhere((s) => s.status == JobsStatus.success);
        b.add(const JobsFilterChanged({JobState.failed}));
      },
      expect: () => [
        const JobsState(status: JobsStatus.loading),
        isA<JobsState>().having((s) => s.jobs.length, 'jobs', 2),
        isA<JobsState>()
            .having((s) => s.jobs.length, 'jobs', 2)
            .having((s) => s.filter, 'filter', {JobState.failed})
            .having((s) => s.status, 'status', JobsStatus.success),
      ],
      verify: (_) {
        verify(() => api.jobs(limit: 200)).called(1);
      },
    );

    blocTest<JobsBloc, JobsState>(
      'reports failure',
      setUp: () {
        when(() => api.jobs(limit: 200))
            .thenThrow(const RuliadApiException(500, 'boom'));
      },
      build: buildBloc,
      act: (b) => b.add(const JobsFetched()),
      expect: () => [
        const JobsState(status: JobsStatus.loading),
        const JobsState(status: JobsStatus.failure, error: 'boom'),
      ],
    );
  });
}
