import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ruliad_api_client/ruliad_api_client.dart';
import 'package:ruliad_app/app/bloc/app_bloc.dart';
import 'package:ruliad_app/chat/voice_cubit.dart';
import 'package:ruliad_app/config/chat_settings_cubit.dart';
import 'package:ruliad_app/config/field_cubit.dart';
import 'package:ruliad_app/config/server_cubit.dart';
import 'package:ruliad_app/ghost/ghost_layer.dart';
import 'package:ruliad_app/home/home.dart';
import 'package:ruliad_app/l10n/l10n.dart';
import 'package:ruliad_app/one/callback_forwarder.dart';
import 'package:ruliad_app/session/session.dart';
import 'package:ruliad_app/sign_in/sign_in.dart';
import 'package:ruliad_app/ui/chrome.dart';
import 'package:ruliad_app/ui/field_backdrop.dart';
import 'package:ruliad_app/ui/glass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruliad_repository/ruliad_repository.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class App extends StatelessWidget {
  const new({super.key, this.apiClient, this.prefs, this.autoSignIn = true});

  /// Injected in tests; built from [ServerCubit] otherwise.
  final RuliadApiClient? apiClient;

  /// Persisted settings (server URL). Null in tests.
  final SharedPreferences? prefs;

  /// Signs in with the default server and account. Tests that drive the
  /// form themselves turn this off.
  final bool autoSignIn;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => SessionCubit(
            initial: autoSignIn
                ? const SessionState.starting()
                : const SessionState.unauthenticated(),
          ),
        ),
        BlocProvider(create: (_) => ServerCubit(prefs: prefs)),
        BlocProvider(create: (_) => ChatSettingsCubit(prefs: prefs)),
        BlocProvider(create: (_) => FieldCubit(prefs: prefs)),
      ],
      child: Builder(
        builder: (context) {
          final session = context.read<SessionCubit>();
          final server = context.read<ServerCubit>();
          return RepositoryProvider<RuliadApiClient>(
            create: (_) =>
                apiClient ??
                RuliadApiClient(
                  baseUrl: server.uri,
                  tokenProvider: () => session.token,
                ),
            child: MultiRepositoryProvider(
              providers: [
                RepositoryProvider(
                  create: (context) => AuthRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => MemoryRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => JobsRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => HealthRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => ChatRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => VoiceRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
                RepositoryProvider(
                  create: (context) => OneRepository(
                    api: context.read<RuliadApiClient>(),
                  ),
                ),
              ],
              child: BlocProvider(
                create: (context) => VoiceCubit(
                  voice: context.read<VoiceRepository>(),
                  health: context.read<HealthRepository>(),
                  prefs: prefs,
                ),
                child: BlocProvider(
                  lazy: false,
                  create: (context) {
                    final bloc = AppBloc(
                      auth: context.read<AuthRepository>(),
                      server: context.read<ServerCubit>(),
                      session: context.read<SessionCubit>(),
                    );
                    if (autoSignIn) bloc.add(const AppStarted());
                    return bloc;
                  },
                  child: const _ServerBridge(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ServerBridge extends StatefulWidget {
  const new();

  @override
  State<_ServerBridge> createState() => _ServerBridgeState();
}

class _ServerBridgeState extends State<_ServerBridge> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        OneCallbackForwarder.instance.follow(context.read<ServerCubit>().uri),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ServerCubit, String>(
      listener: (context, raw) {
        final next = ServerCubit.tryNormalise(raw);
        if (next == null) return;
        context.read<AuthRepository>().baseUrl = next;
        unawaited(OneCallbackForwarder.instance.follow(next));
      },
      child: const AppView(),
    );
  }
}

class AppView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final status = context.select<SessionCubit, SessionStatus>(
      (c) => c.state.status,
    );
    return ShadApp.custom(
      appBuilder: (context) {
        return MaterialApp(
          title: 'Arbiter Ruliad',
          debugShowCheckedModeBanner: false,
          theme: Theme.of(context),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            final field = context.watch<FieldCubit>().state;
            return ShadAppBuilder(
              builder: (context, built) {
                final themed = field
                    ? ShadTheme(
                        data: ruliadFieldTheme(ShadTheme.of(context)),
                        child: ruliadMaterialTheme(context, built, field: true),
                      )
                    : ruliadMaterialTheme(context, built);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (field)
                      const Positioned.fill(
                        child: IgnorePointer(child: FieldBackdrop()),
                      ),
                    themed,
                  ],
                );
              },
              child: GhostLayer(child: child ?? const SizedBox.shrink()),
            );
          },
          home: switch (status) {
            SessionStatus.starting => const Scaffold(body: RuliadSkeleton()),
            SessionStatus.authenticated => const HomePage(),
            SessionStatus.unauthenticated => const SignInPage(),
          },
        );
      },
    );
  }
}
