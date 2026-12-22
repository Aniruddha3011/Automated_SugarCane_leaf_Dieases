import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/clerk_config.dart';
import '../services/auth_service.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/otp_code_input.dart';

class AuthScreen extends StatefulWidget {
  final AuthController controller;
  final VoidCallback? onAuthenticated;

  const AuthScreen({super.key, required this.controller, this.onAuthenticated});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final GlobalKey<OtpCodeInputState> _otpKey = GlobalKey<OtpCodeInputState>();
  late final AnimationController _shakeController;

  String _otpCode = '';
  String? _localValidationError;
  bool _showSuccessCheck = false;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    if (widget.controller.pendingEmail != null) {
      _emailController.text = widget.controller.pendingEmail!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(
        () => _localValidationError = 'Please enter your email address.',
      );
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(
        () => _localValidationError = 'Please enter a valid email address.',
      );
      return;
    }

    setState(() => _localValidationError = null);
    FocusScope.of(context).unfocus();
    await widget.controller.submitEmail(email);
  }

  Future<void> _verifyOtp([String? submittedCode]) async {
    final code = (submittedCode ?? _otpCode).trim();
    if (code.length != 6) {
      setState(
        () => _localValidationError = 'Enter all 6 verification digits.',
      );
      _triggerShake();
      return;
    }

    setState(() => _localValidationError = null);
    final success = await widget.controller.verifyOtp(code);
    if (!mounted) return;

    if (success && widget.controller.isSignedIn) {
      setState(() => _showSuccessCheck = true);
      await Future.delayed(const Duration(milliseconds: 650));
      if (mounted) {
        widget.onAuthenticated?.call();
      }
    } else {
      _triggerShake();
    }
  }

  Future<void> _resendCode() async {
    setState(() => _localValidationError = null);
    await widget.controller.resendOtp();
  }

  void _triggerShake() {
    if (MediaQuery.of(context).disableAnimations) return;
    _shakeController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final status = widget.controller.status;
        final isOtpStep =
            status == AuthFlowStatus.awaitingOtp ||
            status == AuthFlowStatus.verifyingOtp ||
            _showSuccessCheck;
        final reduceMotion = MediaQuery.of(context).disableAnimations;

        return Scaffold(
          backgroundColor: AppTheme.canvas,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 36,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Brand Header
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppTheme.forestDark,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.spa_outlined,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'CANEVISION AI',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.4,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Your farm, in focus',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.forestDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 28),

                          if (!ClerkConfig.isConfigured) _MissingConfigBanner(),

                          AnimatedSwitcher(
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 320),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              final slide = Tween<Offset>(
                                begin: const Offset(0, 0.06),
                                end: Offset.zero,
                              ).animate(animation);
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: slide,
                                  child: child,
                                ),
                              );
                            },
                            child: isOtpStep
                                ? _buildOtpVerificationCard(status)
                                : _buildEmailEntrySection(status),
                          ),

                          const Spacer(),
                          const SizedBox(height: 24),
                          const Divider(color: AppTheme.borderLight, height: 1),
                          const SizedBox(height: 14),
                          Center(
                            child: RichText(
                              textAlign: TextAlign.center,
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                  height: 1.4,
                                ),
                                children: [
                                  TextSpan(
                                    text: "By continuing, you agree to CaneVision's ",
                                  ),
                                  TextSpan(
                                    text: 'Terms',
                                    style: TextStyle(
                                      color: AppTheme.forestDark,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(text: ' and '),
                                  TextSpan(
                                    text: 'Privacy Policy',
                                    style: TextStyle(
                                      color: AppTheme.forestDark,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(text: '.'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmailEntrySection(AuthFlowStatus status) {
    final isSending = status == AuthFlowStatus.sendingCode;
    final error = _localValidationError ?? widget.controller.errorMessage;

    return Column(
      key: const ValueKey('email-step'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.forestDark,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user_outlined, color: Colors.white, size: 14),
              SizedBox(width: 6),
              Text(
                'Secure email sign-in',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Welcome back\nto your fields.',
          style: TextStyle(
            fontSize: 33,
            fontWeight: FontWeight.w700,
            height: 1.12,
            letterSpacing: -0.6,
            color: AppTheme.forestDark,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Enter your email to sign in or create your CaneVision AI account with a one-time code.',
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 26),
        const Text(
          'Email address',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.forestDark,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _emailController,
          enabled: !isSending,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onSubmitted: (_) => _submitEmail(),
          onChanged: (_) {
            if (_localValidationError != null) {
              setState(() => _localValidationError = null);
            }
            widget.controller.clearFeedback();
          },
          style: const TextStyle(
            fontSize: 15,
            color: AppTheme.forestDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'grower@example.com',
            hintStyle: const TextStyle(
              color: AppTheme.textMuted,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: const Icon(
              Icons.mail_outline_rounded,
              color: AppTheme.forestMedium,
              size: 20,
            ),
            filled: true,
            fillColor: AppTheme.cardWhite,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: error != null
                    ? AppTheme.redRotCrimson
                    : AppTheme.borderLight,
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppTheme.forestDark,
                width: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          "We'll send a 6-digit verification code to your inbox.",
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          _FeedbackBanner(message: error, isError: true),
        ],
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: isSending ? null : _submitEmail,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.forestDark,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppTheme.forestDark.withValues(
                alpha: 0.65,
              ),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(27),
              ),
            ),
            child: isSending
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppTheme.limeAccent,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Continue',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: AppTheme.limeAccent,
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.mintSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline_rounded,
                  color: AppTheme.forestDark,
                  size: 18,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Passwordless sign-in powered by Clerk. New and returning growers verify with a one-time email code.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppTheme.forestMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOtpVerificationCard(AuthFlowStatus status) {
    final isVerifying = status == AuthFlowStatus.verifyingOtp;
    final error = _localValidationError ?? widget.controller.errorMessage;
    final info = widget.controller.infoMessage;
    final pendingEmail =
        widget.controller.pendingEmail ?? _emailController.text.trim();

    return Container(
      key: const ValueKey('otp-step'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppTheme.forestDark.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Back to change email + status badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: TextButton.icon(
                  onPressed: isVerifying || _showSuccessCheck
                      ? null
                      : () async {
                          _otpCode = '';
                          setState(() => _localValidationError = null);
                          await widget.controller.changeEmail();
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.forestDark,
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text(
                    'Change email',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.mintSurface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'EMAIL OTP',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppTheme.forestDark,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Animated Icon / Success Checkmark
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: _showSuccessCheck
                ? TweenAnimationBuilder<double>(
                    key: const ValueKey('success-icon'),
                    tween: Tween(begin: 0.6, end: 1.0),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.elasticOut,
                    builder: (_, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppTheme.healthyGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  )
                : Container(
                    key: const ValueKey('mail-icon'),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppTheme.mintSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      color: AppTheme.forestDark,
                      size: 26,
                    ),
                  ),
          ),

          const SizedBox(height: 16),

          Text(
            _showSuccessCheck ? 'Email verified!' : 'Verify your email',
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w700,
              color: AppTheme.forestDark,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "We've sent a verification code to your email address.",
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.mintSubtle,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.alternate_email_rounded,
                  size: 15,
                  color: AppTheme.forestDark,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    pendingEmail,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.forestDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Shake-animated 6-digit OTP input
          AnimatedBuilder(
            animation: _shakeController,
            builder: (context, child) {
              final dx =
                  math.sin(_shakeController.value * math.pi * 4) *
                  8 *
                  (1 - _shakeController.value);
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: OtpCodeInput(
              key: _otpKey,
              enabled: !isVerifying && !_showSuccessCheck,
              hasError: error != null,
              onChanged: (val) {
                _otpCode = val;
                if (_localValidationError != null) {
                  setState(() => _localValidationError = null);
                }
                widget.controller.clearFeedback();
              },
              onCompleted: (val) => _verifyOtp(val),
            ),
          ),

          if (error != null) ...[
            const SizedBox(height: 14),
            _FeedbackBanner(message: error, isError: true),
          ] else if (info != null) ...[
            const SizedBox(height: 14),
            _FeedbackBanner(message: info, isError: false),
          ],

          const SizedBox(height: 20),

          // Verify Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: isVerifying || _showSuccessCheck
                  ? null
                  : () => _verifyOtp(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.forestDark,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppTheme.forestDark.withValues(
                  alpha: 0.65,
                ),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: isVerifying
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppTheme.limeAccent,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Verifying code...',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Verify',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: AppTheme.limeAccent,
                        ),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 14),

          // Resend Code Action
          Center(
            child: widget.controller.isResending
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.forestDark,
                      ),
                    ),
                  )
                : TextButton(
                    onPressed: widget.controller.canResend && !isVerifying
                        ? _resendCode
                        : null,
                    child: Text(
                      widget.controller.resendCooldownSeconds > 0
                          ? 'Resend code in ${widget.controller.resendCooldownSeconds}s'
                          : "Didn't receive a code? Resend code",
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: widget.controller.canResend
                            ? AppTheme.forestDark
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _FeedbackBanner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFEF2F2) : AppTheme.mintSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError
              ? const Color(0xFFFCA5A5)
              : AppTheme.forestMedium.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
            size: 18,
            color: isError ? AppTheme.redRotCrimson : AppTheme.forestDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: isError ? const Color(0xFF991B1B) : AppTheme.forestDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissingConfigBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Clerk Publishable Key Required',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF92400E),
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Run with --dart-define=CLERK_PUBLISHABLE_KEY=pk_test_... for Clerk app ${ClerkConfig.applicationId}.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Color(0xFF78350F),
            ),
          ),
        ],
      ),
    );
  }
}
