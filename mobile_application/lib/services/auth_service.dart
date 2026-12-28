import 'dart:convert';
import 'dart:io';
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/foundation.dart';

enum AuthFlowStatus {
  initial,
  signedOut,
  sendingCode,
  awaitingOtp,
  verifyingOtp,
  authenticated,
  error,
}

@immutable
class AuthUserProfile {
  final String id;
  final String? email;
  final bool emailVerified;
  final String? firstName;
  final String? lastName;
  final String? username;
  final String? imageUrl;

  const AuthUserProfile({
    required this.id,
    this.email,
    this.emailVerified = false,
    this.firstName,
    this.lastName,
    this.username,
    this.imageUrl,
  });

  factory AuthUserProfile.fromClerkUser(clerk.User user) {
    final primaryEmail =
        user.emailAddresses
            ?.where((e) => e.id == user.primaryEmailAddressId)
            .firstOrNull ??
        user.emailAddresses?.firstOrNull;

    return AuthUserProfile(
      id: user.id,
      email: primaryEmail?.emailAddress ?? user.email,
      emailVerified: primaryEmail?.verification?.status.isVerified ?? false,
      firstName: user.firstName,
      lastName: user.lastName,
      username: user.username,
      imageUrl: user.imageUrl ?? user.profileImageUrl,
    );
  }

  String get displayName {
    final custom = _readSavedField('displayName');
    if (custom != null && custom.isNotEmpty) return custom;

    final full = [
      firstName,
      lastName,
    ].where((s) => s != null && s.trim().isNotEmpty).join(' ').trim();
    if (full.isNotEmpty) return full;
    if (username != null && username!.trim().isNotEmpty) return username!;
    if (email != null && email!.contains('@')) {
      final raw = email!.split('@').first;
      final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z]'), ' ').trim();
      if (cleaned.isNotEmpty) {
        final firstWord = cleaned.split(RegExp(r'\s+')).first;
        return '${firstWord[0].toUpperCase()}${firstWord.substring(1).toLowerCase()}';
      }
      return raw;
    }
    return 'Grower';
  }

  /// CaneVision-themed handle shown on the Home header instead of raw email.
  String get caneHandle {
    final customHandle = _readSavedField('caneHandle');
    if (customHandle != null && customHandle.isNotEmpty) {
      return customHandle.startsWith('@') ? customHandle : '@$customHandle';
    }
    if (username != null && username!.trim().isNotEmpty) {
      return '@${username!.trim().toLowerCase()}';
    }
    if (email != null && email!.contains('@')) {
      final local = email!.split('@').first.toLowerCase();
      final clean = local.replaceAll(RegExp(r'[^a-z0-9._]'), '');
      final base = clean.length > 14 ? clean.substring(0, 14) : clean;
      if (base.isNotEmpty) {
        return '@$base.cane';
      }
    }
    return '@grower.cane';
  }

  String? _readSavedField(String key) {
    try {
      final file = File(
        '${Directory.systemTemp.path}/canevision_profile_$id.json',
      );
      if (file.existsSync()) {
        final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final val = data[key]?.toString().trim();
        if (val != null && val.isNotEmpty) return val;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> saveCustomProfile({
    required String userId,
    required String displayName,
    required String caneHandle,
  }) async {
    try {
      final file = File(
        '${Directory.systemTemp.path}/canevision_profile_$userId.json',
      );
      final normalizedHandle = caneHandle.trim().replaceAll(RegExp(r'\s+'), '');
      await file.writeAsString(
        jsonEncode({
          'displayName': displayName.trim(),
          'caneHandle': normalizedHandle,
        }),
      );
    } catch (_) {}
  }

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (displayName.length >= 2) {
      return displayName.substring(0, 2).toUpperCase();
    }
    return displayName.isNotEmpty ? displayName[0].toUpperCase() : 'CV';
  }
}

/// Abstract authentication gateway so additional strategies (e.g. phone/SMS OTP)
/// can be added later without rewriting the UI or API layers.
abstract class AuthGateway {
  bool get isInitialized;
  bool get isSignedIn;
  AuthUserProfile? get currentUser;
  Future<void> startEmailOtp(String email);
  Future<void> verifyEmailOtp(String code);
  Future<void> resendEmailOtp();
  Future<void> resetFlow();
  Future<String?> getSessionToken();
  Future<String?> refreshSessionToken();
  Future<void> signOut();
}

/// Clerk-backed implementation using [ClerkAuthState].
class ClerkAuthService implements AuthGateway {
  ClerkAuthService(this._authState);

  final ClerkAuthState _authState;

  @override
  bool get isInitialized => !_authState.isNotAvailable;

  @override
  bool get isSignedIn => _authState.isSignedIn && _authState.user != null;

  @override
  AuthUserProfile? get currentUser {
    final user = _authState.user;
    if (user == null) return null;
    return AuthUserProfile.fromClerkUser(user);
  }

  bool get isSigningUpFlow => _authState.isSigningUp;
  bool get isSigningInFlow => _authState.isSigningIn;

  String? get pendingEmail {
    return _authState.signIn?.identifier ?? _authState.signUp?.emailAddress;
  }

  @override
  Future<void> startEmailOtp(String email) async {
    final normalized = email.trim();
    if (!_isValidEmail(normalized)) {
      throw const AuthFailure('Please enter a valid email address.');
    }

    // Clear any stale in-progress sign-in/sign-up for a different email
    if ((_authState.isSigningIn &&
            _authState.signIn?.identifier != normalized) ||
        (_authState.isSigningUp &&
            _authState.signUp?.emailAddress != normalized)) {
      await _authState.resetClient();
    }

    try {
      await _authState.attemptSignIn(
        strategy: clerk.Strategy.emailCode,
        identifier: normalized,
      );
      if (_authState.isSignedIn) return;
      if (_authState.signIn?.hasVerification == true) return;

      // If signIn didn't prepare emailCode, check if account doesn't exist
      throw const AuthFailure('Could not initiate email verification.');
    } on clerk.ClerkError catch (err) {
      if (_isIdentifierNotFound(err)) {
        await _startSignUpEmailOtp(normalized);
        return;
      }
      throw AuthFailure(_friendlyClerkError(err));
    } catch (err) {
      if (err is AuthFailure) rethrow;
      throw AuthFailure(_friendlyGenericError(err));
    }
  }

  Future<void> _startSignUpEmailOtp(String email) async {
    try {
      await _authState.resetClient();
      final acceptLegal = _authState.env.user.signUp.legalConsentEnabled;
      await _authState.attemptSignUp(
        strategy: clerk.Strategy.emailCode,
        emailAddress: email,
        legalAccepted: acceptLegal ? true : null,
      );
      if (_authState.isSignedIn) return;

      final signUp = _authState.signUp;
      if (signUp == null) {
        throw const AuthFailure('Unable to start registration with Clerk.');
      }
      if (signUp.missingFields.isNotEmpty) {
        throw AuthFailure(
          'Your Clerk application requires additional sign-up fields '
          '(${signUp.missingFields.map((f) => f.name).join(', ')}). '
          'Disable them in Clerk Dashboard for email-only OTP.',
        );
      }
    } on clerk.ClerkError catch (err) {
      throw AuthFailure(_friendlyClerkError(err));
    } catch (err) {
      if (err is AuthFailure) rethrow;
      throw AuthFailure(_friendlyGenericError(err));
    }
  }

  @override
  Future<void> verifyEmailOtp(String code) async {
    final cleaned = code.trim();
    if (cleaned.length != clerk.Strategy.numericalCodeLength ||
        !RegExp(r'^\d+$').hasMatch(cleaned)) {
      throw const AuthFailure('Enter the 6-digit code sent to your email.');
    }

    try {
      if (_authState.isSigningIn) {
        await _authState.attemptSignIn(
          strategy: clerk.Strategy.emailCode,
          code: cleaned,
        );
      } else if (_authState.isSigningUp) {
        await _authState.attemptSignUp(
          strategy: clerk.Strategy.emailCode,
          emailAddress: _authState.signUp?.emailAddress,
          code: cleaned,
        );
      } else {
        throw const AuthFailure(
          'Verification session expired. Please request a new code.',
        );
      }

      if (!_authState.isSignedIn) {
        final verification =
            _authState.signIn?.verification ??
            _authState.signUp?.verifications[clerk.Field.emailAddress];
        if (verification?.status.isExpired == true) {
          throw const AuthFailure(
            'This verification code has expired. Tap Resend code.',
          );
        }
        throw AuthFailure(
          verification?.errorMessage ??
              'Verification could not be completed. Please try again.',
        );
      }
    } on clerk.ClerkError catch (err) {
      throw AuthFailure(_friendlyClerkError(err));
    } catch (err) {
      if (err is AuthFailure) rethrow;
      throw AuthFailure(_friendlyGenericError(err));
    }
  }

  @override
  Future<void> resendEmailOtp() async {
    try {
      await _authState.resendCode(clerk.Strategy.emailCode);
    } on clerk.ClerkError catch (err) {
      throw AuthFailure(_friendlyClerkError(err));
    } catch (err) {
      throw AuthFailure(_friendlyGenericError(err));
    }
  }

  @override
  Future<void> resetFlow() async {
    try {
      await _authState.resetClient();
    } catch (_) {
      // Ignore reset errors when returning to email input
    }
  }

  @override
  Future<String?> getSessionToken() async {
    if (!isSignedIn) return null;
    try {
      final token = await _authState.sessionToken();
      if (token.isExpired) {
        return await refreshSessionToken();
      }
      return token.jwt;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> refreshSessionToken() async {
    try {
      await _authState.refreshClient();
      if (!isSignedIn) return null;
      final token = await _authState.sessionToken();
      return token.jwt;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _authState.signOut();
    } on clerk.ClerkError catch (err) {
      throw AuthFailure(_friendlyClerkError(err));
    } catch (err) {
      throw AuthFailure(_friendlyGenericError(err));
    }
  }

  bool _isIdentifierNotFound(clerk.ClerkError err) {
    final codes = err.errors?.errors?.map((e) => e.code) ?? const [];
    if (codes.contains('form_identifier_not_found')) return true;
    final msg = err.toString().toLowerCase();
    return msg.contains('couldn\'t find your account') ||
        msg.contains('could not find') ||
        msg.contains('form_identifier_not_found') ||
        msg.contains('not found');
  }

  bool _isValidEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  String _friendlyClerkError(clerk.ClerkError err) {
    final raw = err
        .toString()
        .replaceAll('(ERROR RECEIVED FROM SERVER)', '')
        .trim();
    final lower = raw.toLowerCase();
    if (lower.contains('too many requests') || lower.contains('rate limit')) {
      return 'Too many attempts. Please wait a moment before trying again.';
    }
    if (lower.contains('expired')) {
      return 'Verification code expired. Please request a new code.';
    }
    if (lower.contains('incorrect') || lower.contains('invalid code')) {
      return 'Incorrect verification code. Please check your email and retry.';
    }
    return raw.isNotEmpty
        ? raw
        : 'Authentication request failed. Please try again.';
  }

  String _friendlyGenericError(Object err) {
    final msg = err.toString().toLowerCase();
    if (msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network')) {
      return 'Network unavailable. Check your internet connection and retry.';
    }
    return 'Something went wrong while communicating with Clerk.';
  }
}

class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}
