import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:ui';
import '../../../../core/services/credentials_manager.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/localization/app_localizations.dart';
import 'package:c_billing/common_widgets/glass_bevel_frame.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';

class ChangePasswordPage extends StatefulWidget {
  // If true, shows back button to return to previous screen If false, navigates to login after success (for flyout flow)
  final bool showBackButton;

  // Shown inside the web shell. Skips the top bar and does not pop the shell.
  final bool isEmbedded;

  const ChangePasswordPage({
    super.key,
    this.showBackButton = true,
    this.isEmbedded = false,
  });

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  late AppLocalizations _localizations;

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations(LanguageService.instance.currentLanguage);
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    final oldPassword = _oldPasswordController.text;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    // Validate passwords match
    if (newPassword != confirmPassword) {
      GlassyToast.show(context, _localizations.newPasswordDoNotMatch, kind: GlassyToastKind.warning);
      return;
    }

    // Validate new password is different from old
    if (oldPassword == newPassword) {
      GlassyToast.show(context, _localizations.newPasswordMustDiffer, kind: GlassyToastKind.warning);
      return;
    }

    setState(() => _loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        throw Exception('No user logged in');
      }

      // Re-authenticate user with old password
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: oldPassword,
      );

      await user.reauthenticateWithCredential(credential);
      debugPrint('[DEBUG] Re-authentication successful');

      // Update password
      await user.updatePassword(newPassword);
      debugPrint('[DEBUG] Password updated successfully');
      try {
        await CredentialsManager().updateStoredPassword(newPassword);
      } catch (e) {
        debugPrint('[ERROR] Could not update remembered password: $e');
      }

      setState(() => _loading = false);

      if (mounted) {
        GlassyToast.show(context, _localizations.passwordUpdated);

        // Go back to previous screen
        if (!widget.isEmbedded) Navigator.of(context).pop();
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _loading = false);
      String message;
      switch (e.code) {
        case 'wrong-password':
          message = _localizations.oldPasswordIncorrect;
          break;
        case 'weak-password':
          message = _localizations.newPasswordTooWeak;
          break;
        case 'requires-recent-login':
          message = _localizations.pleaseRelogin;
          break;
        default:
          message = e.message ?? _localizations.failedToUpdatePassword;
      }
      if (mounted) {
        GlassyToast.show(context, message, isError: true);
      }
    } catch (e) {
      setState(() => _loading = false);
      debugPrint('[ERROR] Password update failed: $e');
      if (mounted) {
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      body: Column(
        children: [
          if (!widget.isEmbedded && widget.showBackButton)
            AppTopBar(title: _localizations.changePasswordTitle)
          else if (!widget.isEmbedded)
            AppTopBar(
              title: _localizations.changePasswordTitle,
              showBack: false,
            ),
          Expanded(
            child: Container(
        width: double.infinity,
        height: double.infinity,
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
                : const [
                    AppTheme.green50,
                    AppTheme.grey100,
                    AppTheme.green50,
                  ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: RepaintBoundary(child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 20),
                  // Header Icon
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.lock_reset_rounded,
                        size: 40,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Title
                  Center(
                    child: Text(
                      'Update Your Password',
                      style: AppTextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      _localizations.enterOldAndNew,
                      style: AppTextStyle(
                        fontSize: 14,
                        color: AppColors.secondaryText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Password Card
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: CustomPaint(
                        foregroundPainter: GlassBevelBorderPainter(
                          isDark: false,
                          themeColor: AppColors.action(context),
                          radius: 20,
                          strokeWidth: 1.4,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.isDark(context)
                                ? AppTheme.darkElevated
                                : AppColors.card(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                          children: [
                            // Old Password Field
                            _buildPasswordField(
                              controller: _oldPasswordController,
                              label: _localizations.oldPassword,
                              hint: _localizations.enterOldPassword,
                              obscure: _obscureOld,
                              onToggle: () =>
                                  setState(() => _obscureOld = !_obscureOld),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return _localizations.pleaseEnterOldPassword;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // New Password Field
                            _buildPasswordField(
                              controller: _newPasswordController,
                              label: _localizations.newPassword,
                              hint: _localizations.enterNewPassword,
                              obscure: _obscureNew,
                              onToggle: () =>
                                  setState(() => _obscureNew = !_obscureNew),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return _localizations.pleaseEnterNewPassword;
                                }
                                if (value.length < 6) {
                                  return _localizations.passwordMinLength;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // Confirm Password Field
                            _buildPasswordField(
                              controller: _confirmPasswordController,
                              label: _localizations.confirmPassword,
                              hint: _localizations.reenterNewPassword,
                              obscure: _obscureConfirm,
                              onToggle: () => setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return _localizations
                                      .pleaseConfirmNewPassword;
                                }
                                if (value != _newPasswordController.text) {
                                  return _localizations.passwordsDoNotMatch;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 32),

                            // Update Button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _updatePassword,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.action(context),
                                  disabledBackgroundColor: AppTheme.grey400,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 2,
                                ),
                                child: _loading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                AppTheme.white,
                                              ),
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        _localizations.updatePassword,
                                        style: AppTextStyle(
                                          color: AppTheme.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                              ),
                            ),
                          ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 24),

                  // Security Tips
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.accentSoft(context, 0.1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: AppColors.actionBright(context).withValues(alpha: 0.7),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _localizations.passwordTips,
                              style: AppTextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.actionBright(context).withValues(alpha: 0.8),
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildTipItem(_localizations.useAtLeast6Chars),
                        _buildTipItem(_localizations.includeUpperLower),
                        _buildTipItem(_localizations.addNumbersSpecial),
                        _buildTipItem(_localizations.avoidPersonalInfo),
                      ],
                    ),
                  ),
                ],
              ),
            )),
          ),
        ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTextStyle(
              color: AppColors.mutedText(context),
              fontSize: 14,
              fontFamily: 'Poppins',
            ),
            prefixIcon: Icon(
              Icons.lock_outline,
              color: AppColors.accent(context),
              size: 20,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.accent(context),
                size: 20,
              ),
              onPressed: onToggle,
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: AppColors.action(context),
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.red),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          style: AppTextStyle(
            fontSize: 15,
            fontFamily: 'Poppins',
            color: AppColors.fieldText(context),
          ),
        ),
      ],
    );
  }

  Widget _buildTipItem(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.5),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
                fontFamily: 'Poppins',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
