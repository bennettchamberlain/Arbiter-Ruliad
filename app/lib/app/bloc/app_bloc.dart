import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:ruliad_app/config/app_config.dart';
import 'package:ruliad_app/config/server_cubit.dart';
import 'package:ruliad_app/session/session.dart';
import 'package:ruliad_repository/ruliad_repository.dart';

part 'app_event.dart';

final class AppState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The launch event. Signs in once. Logging out does not run it again.
class AppBloc extends Bloc<AppEvent, AppState> {
  new({
    required AuthRepository auth,
    required this._server,
    required this._session,
  }) : _auth = auth,
       super(const AppState()) {
    on<AppStarted>(_onStarted);
  }

  final AuthRepository _auth;
  final ServerCubit _server;
  final SessionCubit _session;

  Future<void> _onStarted(AppStarted event, Emitter<AppState> emit) async {
    try {
      final uri = ServerCubit.tryNormalise(AppConfig.apiUrl);
      if (uri != null) {
        await _server.set(AppConfig.apiUrl);
        _auth.baseUrl = uri;
      }
      final session = await _auth.signIn(
        handle: AppConfig.handle,
        password: AppConfig.password,
      );
      _session.signedIn(session);
    } on Object {
      _session.signedOut();
    }
  }
}
