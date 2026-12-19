import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

/// Accessible form input with an explicit visible label above the field,
/// persistent helper text, forgiving paste support, and inline error feedback.
class NatiTextField extends StatefulWidget {
  const NatiTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.prefixText,
    this.suffix,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.obscureText = false,
    this.maxLines = 1,
    this.enabled = true,
    this.readOnly = false,
    this.onChanged,
    this.onFieldSubmitted,
    this.focusNode,
    this.autovalidateMode,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final String? helperText;
  final IconData? prefixIcon;
  final String? prefixText;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final int maxLines;
  final bool enabled;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final FocusNode? focusNode;
  final AutovalidateMode? autovalidateMode;

  @override
  State<NatiTextField> createState() => _NatiTextFieldState();
}

class _NatiTextFieldState extends State<NatiTextField> {
  late bool _obscured;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    Widget? resolvedSuffix = widget.suffix;
    if (widget.obscureText) {
      resolvedSuffix = IconButton(
        tooltip: _obscured ? 'Show password' : 'Hide password',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(
          _obscured ? LucideIcons.eye : LucideIcons.eyeOff,
          size: NatiIconSizes.sm,
          color: colors.textSecondary,
        ),
        onPressed: () => setState(() => _obscured = !_obscured),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: textTheme.labelLarge?.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: NatiSpacing.xs),
        TextFormField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          validator: widget.validator,
          autovalidateMode:
              widget.autovalidateMode ?? AutovalidateMode.onUserInteraction,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          obscureText: _obscured,
          maxLines: widget.obscureText ? 1 : widget.maxLines,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onFieldSubmitted,
          style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hintText,
            helperText: widget.helperText,
            helperMaxLines: 2,
            errorMaxLines: 2,
            prefixText: null,
            prefixIcon: widget.prefixText != null
                ? Padding(
                    padding: const EdgeInsets.only(left: 12, right: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.prefixIcon != null) ...[
                          Icon(
                            widget.prefixIcon,
                            size: NatiIconSizes.md,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          widget.prefixText!.trim(),
                          style: textTheme.bodyLarge?.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 1,
                          height: 22,
                          color: colors.borderStrong,
                        ),
                      ],
                    ),
                  )
                : (widget.prefixIcon != null
                      ? Icon(
                          widget.prefixIcon,
                          size: NatiIconSizes.md,
                          color: colors.textSecondary,
                        )
                      : null),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            suffixIcon: resolvedSuffix,
            fillColor: widget.enabled ? colors.surface : colors.surfaceMuted,
          ),
        ),
      ],
    );
  }
}
