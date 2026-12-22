import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application/main.dart';
import 'package:mobile_application/services/auth_service.dart';

class _SignedOutGateway implements AuthGateway {
  @override
  bool get isInitialized => true;
  @override
  bool get isSignedIn => false;
  @override
  AuthUserProfile? get currentUser => null;
  @override
  Future<void> startEmailOtp(String email) async {}
  @override
  Future<void> verifyEmailOtp(String code) async {}
  @override
  Future<void> resendEmailOtp() async {}
  @override
  Future<void> resetFlow() async {}
  @override
  Future<String?> getSessionToken() async => null;
  @override
  Future<String?> refreshSessionToken() async => null;
  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets(
    'Splash screen renders and navigates to Auth screen when signed out',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(CaneVisionApp(testGateway: _SignedOutGateway()));
      expect(find.text('Initializing CaneVision AI...'), findsOneWidget);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back\nto your fields.'), findsOneWidget);
    },
  );
}
