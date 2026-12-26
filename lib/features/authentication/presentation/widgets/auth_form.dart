import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';

/// Background of the pages before sign-in.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: AppColors.isDark(context)
            ? const [
                AppTheme.darkScaffold,
                AppTheme.darkSurface,
                AppTheme.darkScaffold,
              ]
            : const [AppTheme.green50, AppTheme.grey100, AppTheme.green50],
      ),
    ),
    child: child,
  );
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.busy = false,
  });

  final String text;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    child: ElevatedButton(
      onPressed: busy ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.action(context),
        foregroundColor: AppTheme.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: AppColors.actionBright(context),
              ),
            )
          : FittedBox(
              child: Text(
                text,
                style: const AppTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
    ),
  );
}

/// A form field of the pages before sign-in. With [onToggleObscure] it is a
/// password field.
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.validator,
    this.keyboardType,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.enabled = true,
    this.obscure = false,
    this.onToggleObscure,
    this.maxLength,
    this.errorText,
    this.helperText,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final bool enabled;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final int? maxLength;
  final String? errorText;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
    final password = onToggleObscure != null;
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      autofillHints:
          autofillHints ?? (password ? const [AutofillHints.newPassword] : null),
      textCapitalization: textCapitalization,
      autofocus: autofocus,
      obscureText: password && obscure,
      enabled: enabled,
      maxLength: maxLength,
      inputFormatters: keyboardType == TextInputType.number
          ? [FilteringTextInputFormatter.digitsOnly]
          : AppTextCase.formatters(textCapitalization),
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
      validator: validator,
      style: AppTextStyle(
        fontSize: 15,
        color: AppColors.fieldText(context),
        fontFamily: 'Poppins',
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTextStyle(
          fontSize: 14,
          color: AppColors.secondaryText(context),
          fontFamily: 'Poppins',
        ),
        counterText: '',
        errorText: errorText,
        errorMaxLines: 3,
        helperText: helperText,
        helperMaxLines: 3,
        helperStyle: AppTextStyle(
          fontSize: 12,
          color: AppColors.secondaryText(context),
          fontFamily: 'Poppins',
        ),
        filled: true,
        fillColor: AppColors.inputFill(context),
        prefixIcon: Icon(icon, size: 20, color: AppColors.mutedText(context)),
        suffixIcon: password
            ? IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: AppColors.mutedText(context),
                ),
                onPressed: onToggleObscure,
              )
            : null,
        border: border(AppColors.border(context)),
        enabledBorder: border(AppColors.border(context)),
        focusedBorder: border(AppColors.action(context)),
      ),
    );
  }
}
