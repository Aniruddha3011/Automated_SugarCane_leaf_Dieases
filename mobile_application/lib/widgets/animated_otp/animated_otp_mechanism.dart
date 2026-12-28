import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'animated_otp_card.dart';
import 'animated_pendulum.dart';
import 'otp_animation_controller.dart';

/// Combines the isometric floor track, mechanical pendulum, 6 staircase 3D
/// OTP cards, leak-free keyboard/focus handling, and final "Verified" pill morph.
class AnimatedOtpMechanism extends StatefulWidget {
  final OtpMechanismController mechanismController;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onCompleted;
  final VoidCallback? onVerifiedTap;

  const AnimatedOtpMechanism({
    super.key,
    required this.mechanismController,
    required this.enabled,
    required this.onChanged,
    required this.onCompleted,
    this.onVerifiedTap,
  });

  @override
  State<AnimatedOtpMechanism> createState() => AnimatedOtpMechanismState();
}

class AnimatedOtpMechanismState extends State<AnimatedOtpMechanism> {
  static const int _codeLength = 6;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _inputFocusNodes;
  late final List<FocusNode> _keyFocusNodes;
  int _focusedIndex = 0;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(_codeLength, (_) => TextEditingController());
    _keyFocusNodes = List.generate(
      _codeLength,
      (_) => FocusNode(skipTraversal: true),
    );
    _inputFocusNodes = List.generate(_codeLength, (i) {
      final node = FocusNode();
      node.addListener(() {
        if (mounted && node.hasFocus) {
          setState(() => _focusedIndex = i);
        }
      });
      return node;
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _inputFocusNodes) {
      f.dispose();
    }
    for (final k in _keyFocusNodes) {
      k.dispose();
    }
    super.dispose();
  }

  String get currentCode => _controllers.map((c) => c.text).join();

  void clear() {
    for (final c in _controllers) {
      c.clear();
    }
    widget.onChanged('');
    if (mounted && _inputFocusNodes.isNotEmpty) {
      _inputFocusNodes.first.requestFocus();
    }
  }

  void applyPastedCode(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    for (int i = 0; i < _codeLength; i++) {
      _controllers[i].text = i < digits.length ? digits[i] : '';
      if (_controllers[i].text.isNotEmpty) {
        _controllers[i].selection = const TextSelection.collapsed(offset: 1);
      }
    }
    setState(() {});

    final code = currentCode;
    widget.onChanged(code);
    if (code.length == _codeLength) {
      FocusScope.of(context).unfocus();
      widget.onCompleted(code);
    } else if (digits.length < _codeLength) {
      _inputFocusNodes[digits.length].requestFocus();
    }
  }

  void _onBoxChanged(int index, String value) {
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.isEmpty) return;
      int idx = index;
      for (int i = 0; i < digits.length && idx < _codeLength; i++, idx++) {
        _controllers[idx].text = digits[i];
        _controllers[idx].selection = const TextSelection.collapsed(offset: 1);
      }
      setState(() {});
      final code = currentCode;
      widget.onChanged(code);
      if (code.length == _codeLength) {
        FocusScope.of(context).unfocus();
        widget.onCompleted(code);
      } else if (idx < _codeLength) {
        _inputFocusNodes[idx].requestFocus();
      }
      return;
    }

    setState(() {});
    if (value.isNotEmpty) {
      if (index + 1 < _codeLength) {
        _inputFocusNodes[index + 1].requestFocus();
      } else {
        _inputFocusNodes[index].unfocus();
      }
    }

    final code = currentCode;
    widget.onChanged(code);
    if (code.length == _codeLength) {
      widget.onCompleted(code);
    }
  }

  double _cardFallProgress(int index, double cascadeValue) {
    // Staggered domino cascade across the 6 cards
    final start = index * 0.11;
    final end = (start + 0.42).clamp(0.0, 1.0);
    if (cascadeValue <= start) return 0.0;
    if (cascadeValue >= end) return 1.0;
    return Curves.easeInOutCubic.transform(
      (cascadeValue - start) / (end - start),
    );
  }

  double _cardErrorTilt(int index, double errorValue) {
    // Card 1 and Card 2 briefly tilt & recoil when pendulum hits
    if (index > 1 || errorValue <= 0.0) return 0.0;
    final wave = errorValue < 0.45
        ? Curves.easeOut.transform(errorValue / 0.45)
        : 1.0 - Curves.easeInOut.transform((errorValue - 0.45) / 0.55);
    return index == 0 ? wave : wave * 0.55;
  }

  OtpCardTone _cardTone(int index, OtpVisualPhase phase, double cascadeValue) {
    if (phase == OtpVisualPhase.error) return OtpCardTone.error;
    if (phase == OtpVisualPhase.success || phase == OtpVisualPhase.verified) {
      final threshold = index * 0.11;
      if (cascadeValue > threshold || phase == OtpVisualPhase.verified) {
        return OtpCardTone.success;
      }
    }
    return OtpCardTone.normal;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.mechanismController;

    return AnimatedBuilder(
      animation: Listenable.merge([
        ctrl,
        ctrl.cascadeController,
        ctrl.errorController,
        ctrl.morphController,
      ]),
      builder: (context, _) {
        final phase = ctrl.phase;
        final cascadeVal = ctrl.cascadeController.value;
        final errorVal = ctrl.errorController.value;
        final morphVal = Curves.easeInOutCubic.transform(
          ctrl.morphController.value,
        );

        final bool showVerifiedButton =
            phase == OtpVisualPhase.verified || morphVal > 0.55;

        return SizedBox(
          height: showVerifiedButton ? 86 : 190,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Hidden 6-digit TextFields for real keyboard, paste & OTP autofill
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.0,
                    child: Row(
                      children: List.generate(_codeLength, (i) {
                        return Expanded(
                          child: KeyboardListener(
                            focusNode: _keyFocusNodes[i],
                            onKeyEvent: (event) {
                              if (event is KeyDownEvent &&
                                  event.logicalKey ==
                                      LogicalKeyboardKey.backspace &&
                                  _controllers[i].text.isEmpty &&
                                  i > 0) {
                                _controllers[i - 1].clear();
                                _inputFocusNodes[i - 1].requestFocus();
                                setState(() {});
                                widget.onChanged(currentCode);
                              }
                            },
                            child: TextField(
                              controller: _controllers[i],
                              focusNode: _inputFocusNodes[i],
                              enabled: widget.enabled,
                              keyboardType: TextInputType.number,
                              autofillHints: i == 0
                                  ? const [AutofillHints.oneTimeCode]
                                  : null,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (v) => _onBoxChanged(i, v),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),

              if (!showVerifiedButton) ...[
                // Isometric floor track under pendulum & staircase cards
                Positioned.fill(
                  child: Opacity(
                    opacity: (1.0 - morphVal).clamp(0.0, 1.0),
                    child: CustomPaint(
                      painter: _StaircaseTrackPainter(
                        phase: phase,
                        cascadeValue: cascadeVal,
                      ),
                    ),
                  ),
                ),

                // Mechanical Pendulum + 6 Staircase 3D Cards
                Opacity(
                  opacity: (1.0 - morphVal).clamp(0.0, 1.0),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final totalW = constraints.maxWidth;
                      const pendulumW = 58.0;
                      const startX = 62.0;
                      final availableW = (totalW - startX - 6).clamp(
                        210.0,
                        340.0,
                      );
                      final cardW = ((availableW - 30) / 6.0).clamp(28.0, 36.0);
                      final cardH = cardW * 1.72;
                      final stepX = (availableW - cardW) / 5.0;

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            top: 10,
                            child: AnimatedPendulum(
                              controller: ctrl,
                              width: pendulumW,
                              height: 168,
                            ),
                          ),

                          // Staircase 6 cards: rising from bottom-left to top-right with clear gap
                          ...List.generate(_codeLength, (i) {
                            final left = startX + (i * stepX);
                            final top = 92.0 - (i * 12.0);
                            final fall = phase == OtpVisualPhase.success
                                ? _cardFallProgress(i, cascadeVal)
                                : 0.0;
                            final errTilt = phase == OtpVisualPhase.error
                                ? _cardErrorTilt(i, errorVal)
                                : 0.0;

                            return Positioned(
                              left: left,
                              top: top,
                              child: AnimatedOtpCard(
                                width: cardW,
                                height: cardH,
                                digit: _controllers[i].text,
                                isFocused:
                                    widget.enabled &&
                                    phase == OtpVisualPhase.idle &&
                                    _focusedIndex == i,
                                tone: _cardTone(i, phase, cascadeVal),
                                fallProgress: fall,
                                errorTilt: errTilt,
                                onTap: () {
                                  if (widget.enabled &&
                                      phase == OtpVisualPhase.idle) {
                                    _inputFocusNodes[i].requestFocus();
                                  }
                                },
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  ),
                ),
              ],

              // Final Verified Green Pill Button (morphs in smoothly)
              if (showVerifiedButton)
                ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1.0).animate(
                    CurvedAnimation(
                      parent: ctrl.morphController,
                      curve: Curves.easeOutBack,
                    ),
                  ),
                  child: _VerifiedPillButton(onTap: widget.onVerifiedTap),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VerifiedPillButton extends StatelessWidget {
  final VoidCallback? onTap;
  const _VerifiedPillButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFF059669)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.38),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 44),
            const Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Verified',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaircaseTrackPainter extends CustomPainter {
  final OtpVisualPhase phase;
  final double cascadeValue;

  const _StaircaseTrackPainter({
    required this.phase,
    required this.cascadeValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final start = Offset(16, size.height * 0.84);
    final end = Offset(size.width - 12, size.height * 0.49);

    // Isometric stadium rail outline + inner fill matching reference video
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = const Color(0xFFF8FAFC)
        ..strokeWidth = 19
        ..strokeCap = StrokeCap.round,
    );

    // Soft blue-tinted drop shadows under each of the 6 cards along the rail
    final shadowColor = phase == OtpVisualPhase.error
        ? const Color(0x28EF4444)
        : phase == OtpVisualPhase.success
            ? const Color(0x2810B981)
            : const Color(0x263B82F6);
    for (int i = 0; i < 6; i++) {
      final t = 0.22 + (i * 0.145);
      final pt = Offset.lerp(start, end, t)!;
      canvas.drawOval(
        Rect.fromCenter(center: pt + const Offset(2, 4), width: 22, height: 8),
        Paint()
          ..color = shadowColor
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    if (phase == OtpVisualPhase.error) {
      canvas.drawLine(
        start,
        Offset.lerp(start, end, 0.35)!,
        Paint()
          ..color = const Color(0xFFEF4444).withValues(alpha: 0.55)
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    } else if (phase == OtpVisualPhase.success) {
      canvas.drawLine(
        start,
        Offset.lerp(start, end, cascadeValue.clamp(0.0, 1.0))!,
        Paint()
          ..color = const Color(0xFF10B981).withValues(alpha: 0.55)
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StaircaseTrackPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.cascadeValue != cascadeValue;
  }
}
