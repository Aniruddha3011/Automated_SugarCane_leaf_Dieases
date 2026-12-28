import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import 'animated_otp_mechanism.dart';
import 'otp_animation_controller.dart';

/// Complete animated Email OTP verification card matching the reference video's
/// composition, wired to Clerk via [AuthController].
class OtpVerificationCard extends StatefulWidget {
  final AuthController controller;
  final String email;
  final VoidCallback onVerified;

  const OtpVerificationCard({
    super.key,
    required this.controller,
    required this.email,
    required this.onVerified,
  });

  @override
  State<OtpVerificationCard> createState() => _OtpVerificationCardState();
}

class _OtpVerificationCardState extends State<OtpVerificationCard>
    with TickerProviderStateMixin {
  late final OtpMechanismController _mechController;
  final GlobalKey<AnimatedOtpMechanismState> _mechKey =
      GlobalKey<AnimatedOtpMechanismState>();

  String _currentCode = '';
  String? _lastFailedCode;
  String? _localError;
  bool _isSubmitting = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _mechController = OtpMechanismController(vsync: this);
  }

  @override
  void dispose() {
    _mechController.dispose();
    super.dispose();
  }

  String _maskEmail(String email) {
    final trimmed = email.trim();
    final atIdx = trimmed.indexOf('@');
    if (atIdx <= 1) return trimmed;
    final local = trimmed.substring(0, atIdx);
    final domain = trimmed.substring(atIdx);
    final visible = local.length <= 2
        ? local.substring(0, 1)
        : local.substring(0, 2);
    return '$visible${'•' * (local.length - visible.length).clamp(2, 6)}$domain';
  }

  Future<void> _submitOtp(String code) async {
    if (_isSubmitting || _completed) return;
    final cleaned = code.trim();
    if (cleaned.length != 6) {
      setState(() => _localError = 'Enter all 6 verification digits.');
      return;
    }

    final reducedMotion = MediaQuery.of(context).disableAnimations;
    setState(() {
      _isSubmitting = true;
      _localError = null;
      _lastFailedCode = null;
    });

    _mechController.startChecking(reducedMotion: reducedMotion);
    // Let the pendulum wind-up + strike reach Card 1
    if (!reducedMotion) {
      await Future.delayed(const Duration(milliseconds: 380));
    }

    final success = await widget.controller.verifyOtp(cleaned);
    if (!mounted) return;

    if (success && widget.controller.isSignedIn) {
      _completed = true;
      await _mechController.playSuccess(reducedMotion: reducedMotion);
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 950));
      if (mounted) {
        widget.onVerified();
      }
    } else {
      setState(() {
        _lastFailedCode = cleaned;
        _isSubmitting = false;
      });
      await _mechController.playError(reducedMotion: reducedMotion);
      if (!mounted) return;
      _mechKey.currentState?.clear();
      setState(() {
        _currentCode = '';
      });
    }
  }

  Future<void> _handlePaste() async {
    if (_isSubmitting || _completed) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      setState(() => _localError = 'No 6-digit code found in clipboard.');
      return;
    }
    setState(() => _localError = null);
    _mechKey.currentState?.applyPastedCode(digits);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _mechController]),
      builder: (context, _) {
        final phase = _mechController.phase;
        final isVerified = phase == OtpVisualPhase.verified;
        final isError = phase == OtpVisualPhase.error;
        final isChecking = phase == OtpVisualPhase.checking;
        final clerkError = _localError ?? widget.controller.errorMessage;
        final infoMsg = widget.controller.infoMessage;

        final cooldown = widget.controller.resendCooldownSeconds;
        final formattedCooldown = '0:${cooldown.toString().padLeft(2, '0')}';

        String heading = 'Enter the 6-digit code';
        Color headingColor = const Color(0xFF111827);
        if (isVerified) {
          heading = "You're in";
        } else if (isError || (_lastFailedCode != null && clerkError != null)) {
          heading = 'Wrong code';
          headingColor = const Color(0xFFDC2626);
        }

        return AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppTheme.borderLight),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top row: Back to change email + CaneVision badge
              if (!isVerified)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              _mechController.resetToIdle();
                              await widget.controller.changeEmail();
                            },
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.forestDark,
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 17),
                      label: const Text(
                        'Change email',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppTheme.forestDark,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.spa_outlined,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ],
                )
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppTheme.forestDark,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.spa_outlined,
                    color: Colors.white,
                    size: 18,
                  ),
                ),

              const SizedBox(height: 12),

              // Title
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  heading,
                  key: ValueKey(heading),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: headingColor,
                    letterSpacing: -0.4,
                  ),
                ),
              ),

              const SizedBox(height: 6),

              // Subtitle
              if (isVerified)
                const Text(
                  'Email verified · CaneVision session active',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                )
              else if (isChecking)
                const Text(
                  'Checking the code...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                )
              else if (_lastFailedCode != null && clerkError != null)
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                    children: [
                      TextSpan(
                        text: _lastFailedCode,
                        style: const TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const TextSpan(text: " didn't match · Try again"),
                    ],
                  ),
                )
              else
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textSecondary,
                    ),
                    children: [
                      const TextSpan(text: 'Sent to '),
                      TextSpan(
                        text: _maskEmail(widget.email),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 22),

              // Pendulum + 6 Staircase 3D Cards + Verified Morph
              AnimatedOtpMechanism(
                key: _mechKey,
                mechanismController: _mechController,
                enabled: !_isSubmitting && !isVerified,
                onChanged: (val) {
                  _currentCode = val;
                  if (val.isNotEmpty) {
                    if (_localError != null) {
                      setState(() => _localError = null);
                    }
                    widget.controller.clearFeedback();
                  }
                },
                onCompleted: _submitOtp,
                onVerifiedTap: widget.onVerified,
              ),

              if (clerkError != null && !isVerified) ...[
                const SizedBox(height: 10),
                Text(
                  clerkError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ] else if (infoMsg != null && !isVerified) ...[
                const SizedBox(height: 10),
                Text(
                  infoMsg,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.forestMedium,
                  ),
                ),
              ],

              // Bottom row: Paste code · Resend in 0:XX
              if (!isVerified) ...[
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    GestureDetector(
                      onTap: _isSubmitting ? null : _handlePaste,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.content_paste_rounded,
                            size: 15,
                            color: _isSubmitting
                                ? AppTheme.textMuted
                                : const Color(0xFF475569),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Paste code',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _isSubmitting
                                  ? AppTheme.textMuted
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      '·',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (widget.controller.isResending)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.forestDark,
                        ),
                      )
                    else
                      GestureDetector(
                        onTap: widget.controller.canResend && !_isSubmitting
                            ? () {
                                setState(() {
                                  _localError = null;
                                  _lastFailedCode = null;
                                });
                                widget.controller.resendOtp();
                              }
                            : null,
                        child: Text(
                          cooldown > 0
                              ? 'Resend in $formattedCooldown'
                              : 'Resend code',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: widget.controller.canResend && !_isSubmitting
                                ? AppTheme.forestDark
                                : AppTheme.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),

                if (_currentCode.length == 6 &&
                    !_isSubmitting &&
                    phase == OtpVisualPhase.idle) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => _submitOtp(_currentCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.forestDark,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(23),
                        ),
                      ),
                      child: const Text(
                        'Verify',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
