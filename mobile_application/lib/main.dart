import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config/clerk_config.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'state/auth_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const CaneVisionApp());
}

class CaneVisionApp extends StatelessWidget {
  final AuthGateway? testGateway;

  const CaneVisionApp({super.key, this.testGateway});

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'CaneVision',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: AuthRootGate(overrideGateway: testGateway),
    );

    if (testGateway == null && ClerkConfig.isConfigured) {
      return ClerkAuth(
        config: ClerkAuthConfig(publishableKey: ClerkConfig.publishableKey),
        child: app,
      );
    }

    return app;
  }
}

/// Coordinates Splash -> Session Restoration -> Auth / Protected MainShell.
class AuthRootGate extends StatefulWidget {
  final AuthGateway? overrideGateway;

  const AuthRootGate({super.key, this.overrideGateway});

  @override
  State<AuthRootGate> createState() => _AuthRootGateState();
}

class _AuthRootGateState extends State<AuthRootGate> {
  AuthController? _authController;
  ClerkAuthState? _clerkAuthState;
  bool _splashCompleted = false;
  bool _showingAuthFlow = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.overrideGateway != null) {
      if (_authController == null) {
        _authController = AuthController(widget.overrideGateway!);
        _authController!.syncFromGateway();
      }
      return;
    }

    if (ClerkConfig.isConfigured) {
      final clerkState = ClerkAuth.of(context);
      if (_clerkAuthState != clerkState) {
        _clerkAuthState?.removeListener(_onClerkChanged);
        _clerkAuthState = clerkState;
        _clerkAuthState!.addListener(_onClerkChanged);

        final service = ClerkAuthService(clerkState);
        _authController?.dispose();
        _authController = AuthController(service);

        ApiService.instance.configureAuth(
          tokenFetcher: service.getSessionToken,
          tokenRefresher: service.refreshSessionToken,
          onUnauthorized: () => _authController?.signOut(),
        );
        _syncFromClerk();
      }
    } else if (_authController == null) {
      _authController = AuthController(_UnconfiguredAuthGateway());
      _authController!.syncFromGateway();
    }
  }

  void _onClerkChanged() {
    if (mounted) _syncFromClerk();
  }

  void _syncFromClerk() {
    final clerkState = _clerkAuthState;
    if (clerkState == null || _authController == null) return;
    final pendingEmail =
        clerkState.signIn?.identifier ?? clerkState.signUp?.emailAddress;
    _authController!.syncFromGateway(restoredPendingEmail: pendingEmail);
  }

  @override
  void dispose() {
    _clerkAuthState?.removeListener(_onClerkChanged);
    _authController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _authController!;

    if (!_splashCompleted) {
      return SplashScreen(
        onComplete: () {
          if (mounted) {
            setState(() => _splashCompleted = true);
          }
        },
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.isSignedIn) {
          _showingAuthFlow = true;
        }
        if (controller.isSignedIn && !_showingAuthFlow) {
          return MainShell(authController: controller);
        }
        return AuthScreen(
          controller: controller,
          onAuthenticated: () {
            if (mounted) {
              setState(() => _showingAuthFlow = false);
            }
          },
        );
      },
    );
  }
}

class _UnconfiguredAuthGateway implements AuthGateway {
  @override
  bool get isInitialized => true;

  @override
  bool get isSignedIn => false;

  @override
  AuthUserProfile? get currentUser => null;

  @override
  Future<void> startEmailOtp(String email) async {
    throw const AuthFailure(
      'Clerk Publishable Key is missing. Launch with '
      '--dart-define=CLERK_PUBLISHABLE_KEY=pk_test_... for app ${ClerkConfig.applicationId}.',
    );
  }

  @override
  Future<void> verifyEmailOtp(String code) async =>
      throw const AuthFailure('Clerk Publishable Key is missing.');

  @override
  Future<void> resendEmailOtp() async =>
      throw const AuthFailure('Clerk Publishable Key is missing.');

  @override
  Future<void> resetFlow() async {}

  @override
  Future<String?> getSessionToken() async => null;

  @override
  Future<String?> refreshSessionToken() async => null;

  @override
  Future<void> signOut() async {}
}
