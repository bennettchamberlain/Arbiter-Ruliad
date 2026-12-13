import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_app/ui/fault.dart';
import 'package:ruliad_models/ruliad_models.dart';
import 'package:ruliad_repository/ruliad_repository.dart';

part 'sign_in_event.dart';
part 'sign_in_state.dart';

class SignInBloc extends Bloc<SignInEvent, SignInState> {
  new({required AuthRepository auth})
      : _auth = auth,
        super(const SignInState()) {
    on<SignInHandleChanged>(
      (e, emit) => emit(state.copyWith(handle: e.handle, clearError: true)),
    );
    on<SignInPasswordChanged>(
      (e, emit) => emit(state.copyWith(password: e.password, clearError: true)),
    );
    on<SignInSubmitted>(_onSubmitted);
  }

  final AuthRepository _auth;

  Future<void> _onSubmitted(
    SignInSubmitted event,
    Emitter<SignInState> emit,
  ) async {
    if (state.handle.isEmpty || state.password.isEmpty) return;
    emit(state.copyWith(status: SignInStatus.submitting, clearError: true));
    try {
      final session = await _auth.signIn(
        handle: state.handle.trim(),
        password: state.password,
      );
      emit(state.copyWith(status: SignInStatus.success, session: session));
    } on RuliadApiException catch (e) {
      emit(
        state.copyWith(
          status: SignInStatus.failure,
          error: e.statusCode == 401 ? 'Wrong handle or password' : e.shown,
        ),
      );
    } on Exception catch (e) {
      emit(
        state.copyWith(status: SignInStatus.failure, error: shownFault(e)),
      );
    }
  }
}
