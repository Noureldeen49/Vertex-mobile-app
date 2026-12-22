import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'models/vertex_models.dart';
import 'navigation/role_shell.dart';
import 'screens/auth.dart';
import 'services/firebase_repository.dart';
import 'services/vertex_repository.dart';
import 'theme/vertex_theme.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _FirebaseStartup());
}

Future<FirebaseVertexRepository> _openFirebase() async {
  const useEmulator = bool.fromEnvironment('VERTEX_EMULATOR');
  if (useEmulator) {
    if (kIsWeb && !kDebugMode) {
      throw const VertexException(
        'The Firebase emulators on web require a Flutter debug build.',
      );
    }
    // A separate named app keeps emulator calls away from the hosted default app.
    final app = await Firebase.initializeApp(
      name: 'vertex-local',
      demoProjectId: 'demo-vertex-mobile',
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final firestore = FirebaseFirestore.instanceFor(app: app);
    const host = String.fromEnvironment(
      'VERTEX_EMULATOR_HOST',
      defaultValue: '127.0.0.1',
    );
    await auth.useAuthEmulator(host, 9099);
    firestore.settings = const Settings(persistenceEnabled: false);
    firestore.useFirestoreEmulator(host, 8080);
    return FirebaseVertexRepository(auth, firestore);
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  return FirebaseVertexRepository(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
  );
}

class _FirebaseStartup extends StatefulWidget {
  const _FirebaseStartup();

  @override
  State<_FirebaseStartup> createState() => _FirebaseStartupState();
}

class _FirebaseStartupState extends State<_FirebaseStartup> {
  late final Future<FirebaseVertexRepository> startup = _openFirebase();

  @override
  Widget build(BuildContext context) => FutureBuilder<FirebaseVertexRepository>(
    future: startup,
    builder: (context, snapshot) {
      final repo = snapshot.data;
      if (repo == null) {
        return MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(switch (snapshot.error) {
                        final VertexException error => error.message,
                        _ => 'VERTEX could not connect to Firebase. Check the configuration and restart.',
                      }),
                    )
                  : const Brand(height: 45),
            ),
          ),
        );
      }
      return StreamBuilder<User?>(
        stream: repo.auth.authStateChanges(),
        builder: (_, authSnapshot) {
          if (authSnapshot.connectionState == ConnectionState.waiting) {
            return MaterialApp(
              theme: vertexTheme(),
              home: const Scaffold(
                backgroundColor: white,
                body: Center(child: Brand(height: 45)),
              ),
            );
          }
          return VertexApp(repository: repo);
        },
      );
    },
  );
}

class VertexApp extends StatelessWidget {
  const VertexApp({
    super.key,
    required this.repository,
    this.splashDuration = const Duration(milliseconds: 420),
  });
  final VertexRepository repository;
  final Duration splashDuration;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VERTEX · Sports Field Booking',
    debugShowCheckedModeBanner: false,
    theme: vertexTheme(),
    home: _SessionGate(repo: repository, duration: splashDuration),
  );
}

class _SessionGate extends StatefulWidget {
  const _SessionGate({required this.repo, required this.duration});
  final VertexRepository repo;
  final Duration duration;

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  late bool ready;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    ready = widget.duration == Duration.zero;
    if (!ready) {
      timer = Timer(widget.duration, () => setState(() => ready = true));
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      final account = widget.repo.account;
      final repo = widget.repo;
      final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
      if (!ready || live?.loading == true) {
        return const Scaffold(
          backgroundColor: white,
          body: Center(child: Brand(height: 45)),
        );
      }
      if (live?.connectionError case final error?) {
        return Scaffold(
          body: SafeArea(
            child: PageBody(
              children: [
                EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Could not load your session',
                  body: error,
                  action: FilledButton(
                    onPressed: () => runAction(context, live!.retryConnection),
                    child: const Text('Retry'),
                  ),
                ),
                TextButton(
                  onPressed: () => runAction(context, repo.logout),
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        );
      }
      if (account == null) return AuthScreen(repo: widget.repo);
      if (!account.verified) return VerifyScreen(repo: widget.repo);
      return _ProtectedNavigator(
        key: ValueKey(account.id),
        root: RoleShell(repo: widget.repo, role: account.role),
      );
    },
  );
}

class _ProtectedNavigator extends StatefulWidget {
  const _ProtectedNavigator({super.key, required this.root});
  final Widget root;

  @override
  State<_ProtectedNavigator> createState() => _ProtectedNavigatorState();
}

class _ProtectedNavigatorState extends State<_ProtectedNavigator> {
  final navigation = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => navigation.currentState?.maybePop(),
    child: Navigator(
      key: navigation,
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => widget.root),
    ),
  );
}
