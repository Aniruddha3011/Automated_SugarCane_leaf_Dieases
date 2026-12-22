import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._gateway);

  final AuthGateway _gateway;

  AuthFlowStatus _status = AuthFlowStatus.initial;
  String? _pendingEmail;
  String? _errorMessage;
  String? _infoMessage;
  bool _isResending = false;
  int _resendCooldownSeconds = 0;
  Timer? _cooldownTimer;

  AuthFlowStatus get status => _status;
  String? get pendingEmail => _pendingEmail;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  bool get isResending => _isResending;
  int get resendCooldownSeconds => _resendCooldownSeconds;
  bool get canResend => !_isResending && _resendCooldownSeconds == 0;
  bool get isSignedIn => _gateway.isSignedIn;
  AuthUserProfile? get user => _gateway.currentUser;

  /// Syncs state from Clerk's current session (e.g., on app launch or resume).
  void syncFromGateway({String? restoredPendingEmail}) {
    if (_gateway.isSignedIn) {
      _status = AuthFlowStatus.authenticated;
      _errorMessage = null;
      _pendingEmail = null;
      _stopCooldown();
    } else if (_status == AuthFlowStatus.authenticated ||
        _status == AuthFlowStatus.initial) {
      if (restoredPendingEmail != null && restoredPendingEmail.isNotEmpty) {
        _pendingEmail = restoredPendingEmail;
        _status = AuthFlowStatus.awaitingOtp;
      } else {
        _status = AuthFlowStatus.signedOut;
      }
    }
    notifyListeners();
  }

  Future<bool> submitEmail(String email) async {
    final trimmed = email.trim();
    _errorMessage = null;
    _infoMessage = null;
    _status = AuthFlowStatus.sendingCode;
    notifyListeners();

    try {
      await _gateway.startEmailOtp(trimmed);
      if (_gateway.isSignedIn) {
        _status = AuthFlowStatus.authenticated;
        _pendingEmail = null;
        notifyListeners();
        return true;
      }
      _pendingEmail = trimmed;
      _status = AuthFlowStatus.awaitingOtp;
      _startCooldown(30);
      notifyListeners();
      return true;
    } catch (err) {
      _status = AuthFlowStatus.error;
      _errorMessage = err.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyOtp(String code) async {
    _errorMessage = null;
    _infoMessage = null;
    _status = AuthFlowStatus.verifyingOtp;
    notifyListeners();

    try {
      await _gateway.verifyEmailOtp(code);
      if (_gateway.isSignedIn) {
        _status = AuthFlowStatus.authenticated;
        _stopCooldown();
        notifyListeners();
        return true;
      }
      _status = AuthFlowStatus.awaitingOtp;
      _errorMessage = 'Verification did not complete. Please try again.';
      notifyListeners();
      return false;
    } catch (err) {
      _status = AuthFlowStatus.awaitingOtp;
      _errorMessage = err.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> resendOtp() async {
    if (!canResend) return false;
    _isResending = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await _gateway.resendEmailOtp();
      _isResending = false;
      _infoMessage =
          'A new verification code was sent to ${_pendingEmail ?? 'your email'}.';
      _startCooldown(30);
      notifyListeners();
      return true;
    } catch (err) {
      _isResending = false;
      _errorMessage = err.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> changeEmail() async {
    _errorMessage = null;
    _infoMessage = null;
    _stopCooldown();
    await _gateway.resetFlow();
    _pendingEmail = null;
    _status = AuthFlowStatus.signedOut;
    notifyListeners();
  }

  Future<void> signOut() async {
    _errorMessage = null;
    _infoMessage = null;
    _stopCooldown();
    await _gateway.signOut();
    _pendingEmail = null;
    _status = AuthFlowStatus.signedOut;
    notifyListeners();
  }

  void clearFeedback() {
    if (_errorMessage != null || _infoMessage != null) {
      _errorMessage = null;
      _infoMessage = null;
      notifyListeners();
    }
  }

  void _startCooldown(int seconds) {
    _stopCooldown();
    _resendCooldownSeconds = seconds;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCooldownSeconds <= 1) {
        _resendCooldownSeconds = 0;
        timer.cancel();
      } else {
        _resendCooldownSeconds--;
      }
      notifyListeners();
    });
  }

  void _stopCooldown() {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _resendCooldownSeconds = 0;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }
}
