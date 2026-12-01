import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api/candidate_api.dart';
import 'api/client.dart';
import 'api/session.dart';
import 'screens/auth_screen.dart';
import 'screens/home.dart';
import 'ui/components.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final url = ApiClient.configuredUrl();
    final session = SessionController(
      ApiClient(url, http.Client()),
      const FlutterSecureStorage(),
    );
    runApp(PrumoApp(session: session));
    unawaited(session.restore());
  } on ApiException catch (error) {
    runApp(PrumoApp(configurationError: error));
  }
}

class PrumoApp extends StatefulWidget {
  const PrumoApp({super.key, this.session, this.configurationError});

  final SessionController? session;
  final ApiException? configurationError;

  @override
  State<PrumoApp> createState() => _PrumoAppState();
}

class _PrumoAppState extends State<PrumoApp> {
  static const _storage = FlutterSecureStorage();
  static const _themeKey = 'prumo.theme';

  ThemeMode _themeMode = ThemeMode.system;
  Future<void> _themeWrite = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(_restoreTheme());
  }

  Future<void> _restoreTheme() async {
    try {
      final mode = switch (await _storage.read(key: _themeKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      if (mounted && _themeMode == ThemeMode.system && mode != _themeMode) {
        setState(() => _themeMode = mode);
      }
    } catch (_) {
      // A configuração do dispositivo serve como padrão.
    }
  }

  void _toggleTheme() {
    final isDark = switch (_themeMode) {
      ThemeMode.light => false,
      ThemeMode.dark => true,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    final mode = isDark ? ThemeMode.light : ThemeMode.dark;
    setState(() => _themeMode = mode);
    _themeWrite = _themeWrite.then((_) async {
      try {
        await _storage.write(key: _themeKey, value: mode.name);
      } catch (_) {
        // O tema selecionado já foi aplicado ao app.
      }
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Prumo',
    debugShowCheckedModeBanner: false,
    theme: prumoTheme(Brightness.light),
    darkTheme: prumoTheme(Brightness.dark),
    themeMode: _themeMode,
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: widget.session == null
        ? Scaffold(
            appBar: AppBar(
              title: const Text('Prumo'),
              actions: [ThemeToggleButton(onPressed: _toggleTheme)],
            ),
            body: ContentScroll(
              children: [FailureNotice(error: widget.configurationError!)],
            ),
          )
        : _SessionGate(session: widget.session!, onToggleTheme: _toggleTheme),
  );
}

class _SessionGate extends StatelessWidget {
  const _SessionGate({required this.session, required this.onToggleTheme});

  final SessionController session;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      if (session.restoring) {
        return const Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(size: 68),
                Loading(label: 'Restaurando sessão'),
              ],
            ),
          ),
        );
      }
      final error = session.restoreError;
      if (error != null) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Prumo'),
            actions: [ThemeToggleButton(onPressed: onToggleTheme)],
          ),
          body: ContentScroll(
            children: [
              Notice(
                icon: Icons.cloud_off_outlined,
                title: 'A sessão não pôde ser restaurada',
                description: error,
                action: FilledButton(
                  onPressed: session.restore,
                  child: const Text('Tentar novamente'),
                ),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await session.forgetSession();
                  } catch (error) {
                    if (context.mounted) {
                      showMessage(context, errorMessage(error));
                    }
                  }
                },
                child: const Text('Entrar com outra conta'),
              ),
            ],
          ),
        );
      }
      if (session.signedIn) {
        return _SignedIn(
          key: ValueKey(session.subject),
          api: CandidateApi(session),
          onToggleTheme: onToggleTheme,
        );
      }
      return AuthScreen(session: session, onToggleTheme: onToggleTheme);
    },
  );
}

class _SignedIn extends StatefulWidget {
  const _SignedIn({super.key, required this.api, required this.onToggleTheme});

  final CandidateApi api;
  final VoidCallback onToggleTheme;

  @override
  State<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<_SignedIn> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: NavigatorPopHandler<Object?>(
      onPopWithResult: (_) => _navigator.currentState?.maybePop(),
      child: Navigator(
        key: _navigator,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) =>
              HomeScreen(api: widget.api, onToggleTheme: widget.onToggleTheme),
        ),
      ),
    ),
  );
}
