import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class OtpCodeInput extends StatefulWidget {
  final int length;
  final bool enabled;
  final bool hasError;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;

  const OtpCodeInput({
    super.key,
    this.length = 6,
    this.enabled = true,
    this.hasError = false,
    required this.onChanged,
    this.onCompleted,
  });

  @override
  State<OtpCodeInput> createState() => OtpCodeInputState();
}

class OtpCodeInputState extends State<OtpCodeInput> {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  int _focusedIndex = -1;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (i) {
      final node = FocusNode();
      node.addListener(() {
        if (mounted) {
          setState(() {
            _focusedIndex = node.hasFocus
                ? i
                : (_focusedIndex == i ? -1 : _focusedIndex);
          });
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
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void clear() {
    for (final c in _controllers) {
      c.clear();
    }
    widget.onChanged('');
    if (_focusNodes.isNotEmpty) {
      _focusNodes.first.requestFocus();
    }
  }

  String get currentCode => _controllers.map((c) => c.text).join();

  void _handlePaste(String pasted, int startIndex) {
    final digits = pasted.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;

    int idx = startIndex;
    for (int i = 0; i < digits.length && idx < widget.length; i++, idx++) {
      _controllers[idx].text = digits[i];
      _controllers[idx].selection = const TextSelection.collapsed(offset: 1);
    }

    final code = currentCode;
    widget.onChanged(code);
    if (code.length == widget.length) {
      FocusScope.of(context).unfocus();
      widget.onCompleted?.call(code);
    } else if (idx < widget.length) {
      _focusNodes[idx].requestFocus();
    }
  }

  void _onBoxChanged(int index, String value) {
    if (value.length > 1) {
      _handlePaste(value, index);
      return;
    }

    if (value.isNotEmpty) {
      if (index + 1 < widget.length) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    }

    final code = currentCode;
    widget.onChanged(code);
    if (code.length == widget.length) {
      widget.onCompleted?.call(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(widget.length, (i) {
        final isFocused = _focusedIndex == i;
        final hasValue = _controllers[i].text.isNotEmpty;

        Color borderColor = AppTheme.borderLight;
        double borderWidth = 1.3;
        Color fillColor = AppTheme.cardWhite;

        if (widget.hasError) {
          borderColor = AppTheme.redRotCrimson;
          borderWidth = 1.6;
          fillColor = const Color(0xFFFEF2F2);
        } else if (isFocused) {
          borderColor = AppTheme.forestDark;
          borderWidth = 2.0;
          fillColor = AppTheme.mintSubtle.withValues(alpha: 0.55);
        } else if (hasValue) {
          borderColor = AppTheme.forestMedium;
          borderWidth = 1.5;
        }

        return Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: i == 0 || i == widget.length - 1 ? 2 : 3.5,
            ),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              height: 56,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: borderWidth),
                boxShadow: isFocused
                    ? [
                        BoxShadow(
                          color: AppTheme.forestDark.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: KeyboardListener(
                focusNode: FocusNode(skipTraversal: true),
                onKeyEvent: (event) {
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.backspace &&
                      _controllers[i].text.isEmpty &&
                      i > 0) {
                    _controllers[i - 1].clear();
                    _focusNodes[i - 1].requestFocus();
                    widget.onChanged(currentCode);
                  }
                },
                child: TextField(
                  controller: _controllers[i],
                  focusNode: _focusNodes[i],
                  enabled: widget.enabled,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  textInputAction: i == widget.length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  autofillHints: i == 0
                      ? const [AutofillHints.oneTimeCode]
                      : null,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.forestDark,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) => _onBoxChanged(i, val),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
