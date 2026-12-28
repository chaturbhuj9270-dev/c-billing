import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/password_reset_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/glassy_toast.dart';
import '../widgets/auth_form.dart';

enum _Step { email, code, link }

/// Reset a forgotten password by email. Pops with the email address when the
/// user goes back to sign in with the new password.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({
    super.key,
    this.email = '',
    this.service = const PasswordResetService(),
  });

  final String email;
  final PasswordResetService service;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _resendWait = 60;

  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _language = LanguageService.instance.currentLanguage;
  late final _l10n = AppLocalizations(_language);

  _Step _step = _Step.email;
  bool _busy = false;
  bool _obscure = true;
  String? _codeError;
  int _wait = 0;
  Timer? _waitTimer;

  @override
  void dispose() {
    _waitTimer?.cancel();
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _countDown(int seconds) {
    _waitTimer?.cancel();
    setState(() => _wait = seconds);
    if (seconds > 0) {
      _waitTimer = Timer(
        const Duration(seconds: 1),
        () => _countDown(seconds - 1),
      );
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on PasswordResetException catch (e) {
      if (!mounted) return;
      if (e.error == PasswordResetError.code) {
        setState(() => _codeError = _l10n.resetCodeWrong);
        return;
      }
      GlassyToast.show(
        context,
        switch (e.error) {
          PasswordResetError.email => _l10n.invalidEmailAddress,
          PasswordResetError.password => _l10n.passwordMinLength,
          PasswordResetError.tooMany => _l10n.resetTooMany,
          PasswordResetError.network => _l10n.resetNoInternet,
          _ => _l10n.resetFailed,
        },
        isError: true,
      );
    } catch (e) {
      debugPrint('[ERROR] Password reset: $e');
      if (mounted) {
        GlassyToast.show(context, _l10n.resetFailed, isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (_step == _Step.email && !_formKey.currentState!.validate()) return;
    await _run(() async {
      final next = await widget.service.request(_email.text.trim(), _language);
      if (!mounted) return;
      setState(() {
        _step = next == PasswordResetStep.enterCode ? _Step.code : _Step.link;
        _code.clear();
        _codeError = null;
      });
      _countDown(_resendWait);
    });
  }

  /// For users whose code email does not arrive.
  Future<void> _sendLink() => _run(() async {
    await widget.service.sendLink(_email.text.trim(), _language);
    if (!mounted) return;
    setState(() => _step = _Step.link);
    _countDown(_resendWait);
  });

  Future<void> _reset() async {
    setState(() => _codeError = null);
    if (!_formKey.currentState!.validate()) return;
    await _run(() async {
      await widget.service.confirm(
        email: _email.text.trim(),
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
      GlassyToast.show(context, _l10n.resetDone);
      _backToLogin();
    });
  }

  void _backToLogin() => Navigator.of(context).pop(_email.text.trim());

  void _changeEmail() {
    _countDown(0);
    setState(() => _step = _Step.email);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: AuthBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
                  child: RepaintBoundary(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Form(
                      key: _formKey,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: switch (_step) {
                            _Step.email => _buildEmailStep(),
                            _Step.code => _buildCodeStep(),
                            _Step.link => _buildLinkStep(),
                          },
                        ),
                      ),
                    ),
                  )),
                ),
              ),
              Positioned(
                left: 8,
                top: 8,
                child: IconButton(
                  tooltip: _l10n.backToLogin,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.primaryText(context),
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildEmailStep() => [
    ..._buildHeading(
      Icons.lock_reset_rounded,
      _l10n.forgotPasswordQuestion,
      _l10n.resetIntro,
    ),
    _buildField(
      key: const ValueKey('reset-email'),
      controller: _email,
      label: _l10n.emailAddress,
      icon: Icons.mail_outline,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      autofocus: _email.text.isEmpty,
      validator: (value) =>
          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value!.trim())
          ? null
          : _l10n.invalidEmailAddress,
      onSubmitted: _send,
    ),
    const SizedBox(height: 24),
    _buildPrimaryButton(_l10n.resetSendCode, _send),
    const SizedBox(height: 8),
    _buildLink(_l10n.backToLogin, _backToLogin),
  ];

  List<Widget> _buildCodeStep() => [
    ..._buildHeading(
      Icons.mark_email_read_outlined,
      _l10n.resetNewPasswordTitle,
      _l10n.resetCodeSent,
    ),
    _buildEmailLine(),
    const SizedBox(height: 20),
    _buildField(
      key: const ValueKey('reset-code'),
      controller: _code,
      label: _l10n.enterSixDigitCode,
      icon: Icons.pin_outlined,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      autofocus: true,
      maxLength: 6,
      errorText: _codeError,
      validator: (value) =>
          value!.length == 6 ? null : _l10n.enterSixDigitCode,
    ),
    const SizedBox(height: 16),
    _buildField(
      key: const ValueKey('reset-password'),
      controller: _password,
      label: _l10n.newPassword,
      icon: Icons.lock_outline,
      password: true,
      validator: (value) =>
          value!.length >= 6 ? null : _l10n.passwordMinLength,
    ),
    const SizedBox(height: 16),
    _buildField(
      key: const ValueKey('reset-confirm'),
      controller: _confirm,
      label: _l10n.confirmPassword,
      icon: Icons.lock_outline,
      password: true,
      validator: (value) =>
          value == _password.text ? null : _l10n.passwordsDoNotMatch,
      onSubmitted: _reset,
    ),
    const SizedBox(height: 10),
    _buildNote(_l10n.resetOtherDevices),
    const SizedBox(height: 20),
    _buildPrimaryButton(_l10n.resetPasswordAction, _reset),
    const SizedBox(height: 8),
    _buildResend(),
    _buildLink(_l10n.resetUseLink, _wait > 0 ? null : _sendLink),
  ];

  List<Widget> _buildLinkStep() => [
    ..._buildHeading(
      Icons.mark_email_read_outlined,
      _l10n.resetCheckEmail,
      _l10n.resetLinkSent,
    ),
    _buildEmailLine(),
    const SizedBox(height: 16),
    _buildNote(_l10n.resetLinkSteps),
    const SizedBox(height: 24),
    _buildPrimaryButton(_l10n.backToLogin, _backToLogin),
    const SizedBox(height: 8),
    _buildResend(),
  ];

  List<Widget> _buildHeading(IconData icon, String title, String text) => [
    Center(
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color: AppColors.accentSoft(context, 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 36, color: AppColors.actionBright(context)),
      ),
    ),
    const SizedBox(height: 20),
    Text(
      title,
      textAlign: TextAlign.center,
      style: AppTextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText(context),
        fontFamily: 'Poppins',
      ),
    ),
    const SizedBox(height: 8),
    _buildNote(text, size: 14),
    const SizedBox(height: 20),
  ];

  Widget _buildNote(String text, {double size = 12.5}) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTextStyle(
      fontSize: size,
      height: 1.45,
      color: AppColors.secondaryText(context),
      fontFamily: 'Poppins',
    ),
  );

  /// The address, so a typing mistake is seen, with a way back to correct it.
  Widget _buildEmailLine() => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        _email.text.trim(),
        style: AppTextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.primaryText(context),
          fontFamily: 'Poppins',
        ),
      ),
      _buildLink(_l10n.resetChangeEmail, _changeEmail),
    ],
  );

  Widget _buildResend() => _buildLink(
    _wait > 0 ? '${_l10n.resendIn} $_wait s' : _l10n.resetSendAgain,
    _wait > 0 ? null : (_step == _Step.link ? _sendLink : _send),
  );

  Widget _buildLink(String text, VoidCallback? onPressed) => TextButton(
    onPressed: _busy ? null : onPressed,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: onPressed == null
            ? AppColors.mutedText(context)
            : AppColors.actionBright(context),
        fontFamily: 'Poppins',
      ),
    ),
  );

  Widget _buildPrimaryButton(String text, VoidCallback onPressed) =>
      AuthPrimaryButton(text: text, onPressed: onPressed, busy: _busy);

  Widget _buildField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required FormFieldValidator<String> validator,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    bool autofocus = false,
    bool password = false,
    int? maxLength,
    String? errorText,
    VoidCallback? onSubmitted,
  }) => AuthTextField(
    key: key,
    controller: controller,
    label: label,
    icon: icon,
    validator: validator,
    keyboardType: keyboardType,
    autofillHints: autofillHints,
    autofocus: autofocus,
    enabled: !_busy,
    obscure: _obscure,
    onToggleObscure: password
        ? () => setState(() => _obscure = !_obscure)
        : null,
    maxLength: maxLength,
    errorText: errorText,
    onSubmitted: onSubmitted,
  );
}
