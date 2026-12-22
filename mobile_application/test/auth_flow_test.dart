import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application/main.dart';
import 'package:mobile_application/services/auth_service.dart';

class FakeAuthGateway implements AuthGateway {
  bool signedIn;
  AuthUserProfile? profile;
  String? lastEmail;
  int resendCount = 0;
  String expectedOtp = '123456';

  FakeAuthGateway({this.signedIn = false, this.profile});

  @override
  bool get isInitialized => true;

  @override
  bool get isSignedIn => signedIn;

  @override
  AuthUserProfile? get currentUser => profile;

  @override
  Future<void> startEmailOtp(String email) async {
    lastEmail = email;
  }

  @override
  Future<void> verifyEmailOtp(String code) async {
    if (code != expectedOtp) {
      throw const AuthFailure(
        'Incorrect verification code. Please check your email and retry.',
      );
    }
    signedIn = true;
    profile = AuthUserProfile(
      id: 'user_test_123',
      email: lastEmail ?? 'grower@example.com',
      emailVerified: true,
      firstName: 'Ama',
    );
  }

  @override
  Future<void> resendEmailOtp() async {
    resendCount++;
  }

  @override
  Future<void> resetFlow() async {}

  @override
  Future<String?> getSessionToken() async => signedIn ? 'test.jwt.token' : null;

  @override
  Future<String?> refreshSessionToken() async =>
      signedIn ? 'test.jwt.refreshed' : null;

  @override
  Future<void> signOut() async {
    signedIn = false;
    profile = null;
  }
}

void main() {
  testWidgets('Session restoration routes directly to Home after Splash', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final gateway = FakeAuthGateway(
      signedIn: true,
      profile: const AuthUserProfile(
        id: 'user_restored',
        email: 'ama@riverbend.com',
        emailVerified: true,
        firstName: 'Ama',
      ),
    );

    await tester.pumpWidget(CaneVisionApp(testGateway: gateway));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    expect(find.text('Good morning, Ama'), findsOneWidget);
    expect(find.text('Scan your crop'), findsOneWidget);
  });

  testWidgets('Email validation, OTP error, OTP success, and Logout flow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final gateway = FakeAuthGateway(signedIn: false);

    await tester.pumpWidget(CaneVisionApp(testGateway: gateway));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    // Empty email validation
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Please enter your email address.'), findsOneWidget);

    // Invalid email validation
    await tester.enterText(find.byType(TextField).first, 'invalid-email');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);

    // Valid email -> OTP Verification Card
    await tester.enterText(find.byType(TextField).first, 'farmer@cane.org');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.text('farmer@cane.org'), findsOneWidget);

    // Enter wrong OTP across the 6 boxes
    final otpBoxes = find.byType(TextField);
    expect(otpBoxes, findsNWidgets(6));
    for (int i = 0; i < 6; i++) {
      await tester.enterText(otpBoxes.at(i), '9');
    }
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Incorrect verification code. Please check your email and retry.',
      ),
      findsOneWidget,
    );

    // Enter correct OTP (123456)
    const validDigits = ['1', '2', '3', '4', '5', '6'];
    for (int i = 0; i < 6; i++) {
      await tester.enterText(otpBoxes.at(i), validDigits[i]);
    }
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    // Authenticated Home Screen
    expect(find.text('Good morning, Ama'), findsOneWidget);

    // Logout via avatar sheet
    await tester.tap(find.text('AM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    // Returned to AuthScreen
    expect(find.text('Welcome back\nto your fields.'), findsOneWidget);
  });
}
