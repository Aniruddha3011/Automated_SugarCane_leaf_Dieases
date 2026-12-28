import 'package:flutter/material.dart';

enum OtpVisualPhase { idle, checking, error, success, verified }

/// Coordinates the mechanical pendulum swing, 6-card domino cascade / error
/// recoil, and final morph into the green "Verified" button.
class OtpMechanismController extends ChangeNotifier {
  OtpMechanismController({required TickerProvider vsync})
    : pendulumController = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 1600),
      )..repeat(reverse: true),
      strikeController = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 420),
      ),
      cascadeController = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 950),
      ),
      errorController = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 780),
      ),
      morphController = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 520),
      );

  final AnimationController pendulumController;
  final AnimationController strikeController;
  final AnimationController cascadeController;
  final AnimationController errorController;
  final AnimationController morphController;

  OtpVisualPhase _phase = OtpVisualPhase.idle;
  OtpVisualPhase get phase => _phase;

  bool _disposed = false;

  void startChecking({bool reducedMotion = false}) {
    if (_disposed) return;
    _phase = OtpVisualPhase.checking;
    errorController.reset();
    cascadeController.reset();
    morphController.reset();
    pendulumController.stop();
    if (reducedMotion) {
      strikeController.value = 1.0;
    } else {
      strikeController.repeat(reverse: true);
    }
    notifyListeners();
  }

  Future<void> playError({bool reducedMotion = false}) async {
    if (_disposed) return;
    _phase = OtpVisualPhase.error;
    notifyListeners();

    if (reducedMotion) {
      errorController.value = 0.5;
      await Future.delayed(const Duration(milliseconds: 900));
    } else {
      await errorController.forward(from: 0.0);
    }
    if (_disposed) return;

    errorController.reset();
    strikeController.reset();
    _phase = OtpVisualPhase.idle;
    if (!reducedMotion) {
      pendulumController.repeat(reverse: true);
    }
    notifyListeners();
  }

  Future<void> playSuccess({bool reducedMotion = false}) async {
    if (_disposed) return;
    _phase = OtpVisualPhase.success;
    notifyListeners();

    if (reducedMotion) {
      cascadeController.value = 1.0;
      morphController.value = 1.0;
    } else {
      await cascadeController.forward(from: 0.0);
      if (_disposed) return;
      await Future.delayed(const Duration(milliseconds: 160));
      if (_disposed) return;
      await morphController.forward(from: 0.0);
    }

    if (_disposed) return;
    _phase = OtpVisualPhase.verified;
    notifyListeners();
  }

  void resetToIdle({bool reducedMotion = false}) {
    if (_disposed) return;
    _phase = OtpVisualPhase.idle;
    strikeController.reset();
    cascadeController.reset();
    errorController.reset();
    morphController.reset();
    if (!reducedMotion && !pendulumController.isAnimating) {
      pendulumController.repeat(reverse: true);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    pendulumController.dispose();
    strikeController.dispose();
    cascadeController.dispose();
    errorController.dispose();
    morphController.dispose();
    super.dispose();
  }
}
