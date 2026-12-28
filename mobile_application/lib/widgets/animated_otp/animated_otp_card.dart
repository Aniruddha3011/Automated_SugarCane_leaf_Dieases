import 'dart:math' as math;

import 'package:flutter/material.dart';

enum OtpCardTone { normal, error, success }

/// Individual 3D OTP digit slab with perspective tilt, extruded side thickness,
/// glow shadows, and animated digit entry.
class AnimatedOtpCard extends StatelessWidget {
  final String digit;
  final bool isFocused;
  final OtpCardTone tone;
  final double fallProgress; // 0.0 upright -> 1.0 fallen flat (domino)
  final double errorTilt; // 0.0 upright -> 1.0 blocked tilt
  final VoidCallback onTap;
  final double width;
  final double height;

  const AnimatedOtpCard({
    super.key,
    required this.digit,
    required this.isFocused,
    required this.tone,
    this.fallProgress = 0.0,
    this.errorTilt = 0.0,
    required this.onTap,
    this.width = 34,
    this.height = 58,
  });

  @override
  Widget build(BuildContext context) {
    final bool isError = tone == OtpCardTone.error;
    final bool isSuccess = tone == OtpCardTone.success;

    final List<Color> faceColors = isError
        ? const [Color(0xFFF87171), Color(0xFFDC2626)]
        : isSuccess
        ? const [Color(0xFF34D399), Color(0xFF059669)]
        : isFocused
        ? const [Color(0xFFFFFFFF), Color(0xFFE0ECFF)]
        : const [Color(0xFFFFFFFF), Color(0xFFF1F6FF)];

    final Color edgeColor = isError
        ? const Color(0xFF991B1B)
        : isSuccess
        ? const Color(0xFF047857)
        : isFocused
        ? const Color(0xFF93C5FD)
        : const Color(0xFFCBD5E1);

    final Color borderColor = isError
        ? const Color(0xFFFCA5A5)
        : isSuccess
        ? const Color(0xFF6EE7B7)
        : isFocused
        ? const Color(0xFF3B82F6)
        : const Color(0xFFE2E8F0);

    final Color glowColor = isError
        ? const Color(0x55EF4444)
        : isSuccess
        ? const Color(0x5510B981)
        : isFocused
        ? const Color(0x403B82F6)
        : const Color(0x2264748B);

    final Color digitColor = (isError || isSuccess)
        ? Colors.white
        : const Color(0xFF0F172A);

    // Isometric 3D perspective + domino fall / error tilt
    final double tipAngle =
        (fallProgress * (math.pi * 0.42)) + (errorTilt * 0.32);
    final double liftY = isFocused && fallProgress == 0 ? -4.0 : 0.0;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0024)
      ..rotateY(-0.32)
      ..rotateX(tipAngle);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, liftY, 0),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: matrix,
          child: SizedBox(
            width: width + 6,
            height: height + 4,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 3D extruded right & bottom thickness slab
                Positioned(
                  left: 5,
                  top: 3,
                  child: Container(
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      color: edgeColor,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: glowColor,
                          blurRadius: isFocused || isError || isSuccess
                              ? 14
                              : 9,
                          offset: const Offset(2, 6),
                        ),
                      ],
                    ),
                  ),
                ),

                // Front glass/gradient face
                Positioned(
                  left: 0,
                  top: 0,
                  child: Container(
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: faceColors,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: borderColor,
                        width: isFocused ? 1.6 : 1.1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 170),
                      switchInCurve: Curves.easeOutBack,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, anim) {
                        return FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.65,
                              end: 1.0,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: digit.isEmpty
                          ? const SizedBox.shrink(key: ValueKey('empty'))
                          : Text(
                              digit,
                              key: ValueKey('digit-$digit'),
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: digitColor,
                                height: 1.0,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
