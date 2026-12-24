import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/access/access_control_service.dart';
import '../../../../core/services/subscription_service.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'email_verification_page.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> with TickerProviderStateMixin {
  final _firstController = TextEditingController();
  final _middleController = TextEditingController();
  final _lastController = TextEditingController();
  final _addressController = TextEditingController();
  final _emailController = TextEditingController();
  final _contactController = TextEditingController();

  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscure = true;
  late AppLocalizations _localizations;
  late final AnimationController _animController;
  late final AnimationController _staggerController;
  late final Animation<Offset> _offsetAnimation;
  late final Animation<double> _opacityAnimation;
  late final List<Animation<Offset>> _fieldAnimations;
  late final List<Animation<double>> _fieldFadeAnimations;

  @override
  void dispose() {
    _animController.dispose();
    _staggerController.dispose();
    _firstController.dispose();
    _middleController.dispose();
    _lastController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations(LanguageService.instance.currentLanguage);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeIn));

    // Staggered field animations (8 fields)
    _fieldAnimations = List.generate(8, (index) {
      final start = index * 0.08;
      final end = start + 0.4;
      return Tween<Offset>(
        begin: const Offset(0, 0.15),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(
            start.clamp(0.0, 1.0),
            end.clamp(0.0, 1.0),
            curve: Curves.easeOutCubic,
          ),
        ),
      );
    });

    _fieldFadeAnimations = List.generate(8, (index) {
      final start = index * 0.08;
      final end = start + 0.4;
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(
            start.clamp(0.0, 1.0),
            end.clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ),
      );
    });

    Future.delayed(
      const Duration(milliseconds: 150),
      () => _animController.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 600),
      () => _staggerController.forward(),
    );
  }

  void _submit() {
    final email = _emailController.text.trim();
    final contact = _contactController.text.trim();
    final pw = _passwordController.text;
    final cpw = _confirmController.text;

    // Validate all required fields
    if (email.isEmpty || contact.isEmpty || pw.isEmpty || cpw.isEmpty) {
      GlassyToast.show(context, _localizations.pleaseFillAllFields, kind: GlassyToastKind.warning);
      return;
    }

    if (pw != cpw) {
      GlassyToast.show(context, _localizations.passwordsDoNotMatch, kind: GlassyToastKind.warning);
      return;
    }

    // Validate phone number format
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(contact)) {
      GlassyToast.show(context, _localizations.enterValid10DigitPhone, kind: GlassyToastKind.warning);
      return;
    }

    // Create user with email and password
    FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: pw)
        .then((userCredential) async {
          if (!mounted) return;
          final currentUser = userCredential.user;
          if (currentUser == null) {
            GlassyToast.show(context, _localizations.accountCreationFailed, isError: true);
            return;
          }

          debugPrint('[DEBUG] User account created: ${currentUser.uid}');
          AccessControlService.instance.clear();
          await SubscriptionService().clearAccessCache();
          try {
            await currentUser.getIdToken(true);
          } catch (e) {
            debugPrint('[ERROR] Token refresh after signup failed: $e');
          }

          try {
            debugPrint('[DEBUG] Writing user profile to Firestore...');
            final doc = FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid);
            // Must satisfy creatingInactiveSubscription() in firestore.rules:
            // never write a paid subscriptionDate from the client. A non-null
            // subscriptionDate here was denied on create, so first-time shop
            // details (and every other write) failed hasActiveSubscription.
            await doc.set({
              'firstName': _firstController.text.trim(),
              'middleName': _middleController.text.trim(),
              'lastName': _lastController.text.trim(),
              'address': _addressController.text.trim(),
              'email': email,
              'contact': contact,
              'createdAt': FieldValue.serverTimestamp(),
              // Unpaid until a paid subscription is activated. Never write a
              // client paid subscriptionDate at signup.
              'subscriptionDate': null,
              'subscriptionStatus': 'inactive',
              'emailVerifiedAtSignup': false,
              // One employee login by default. Support raises this on users/{uid}.
              'employeeLoginLimit': 1,
            });
            await SubscriptionService.cacheTrialStartLocally(currentUser.uid);
            debugPrint(
              '[DEBUG] Firestore write successful for UID: ${currentUser.uid}',
            );

            // Free Firebase email verification — must complete before app access.
            try {
              await currentUser.sendEmailVerification();
              debugPrint('[DEBUG] Verification email sent to $email');
            } catch (e) {
              debugPrint('[ERROR] Failed to send verification email: $e');
            }

            if (mounted) {
              GlassyToast.show(context, _localizations.verificationEmailSent);
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => EmailVerificationPage(email: email),
                ),
              );
            }
          } catch (e) {
            debugPrint('[ERROR] Account setup error: $e');
            if (mounted) {
              GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e), isError: true);
            }
          }
        })
        .catchError((e) {
          debugPrint('[ERROR] Account creation failed: $e');
          if (mounted) {
            final msg = e is FirebaseAuthException
                ? e.message ?? 'Account creation failed'
                : e.toString();
            GlassyToast.show(context, GlassyToastStyle.userFacingMessage(msg), isError: true);
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Container(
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
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  // Branding - Logo and C-BILLING text
                  SlideTransition(
                    position: _offsetAnimation,
                    child: FadeTransition(
                      opacity: _opacityAnimation,
                      child: Column(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: AppTheme.headerDarkStart,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.action(context).withValues(alpha: 0.28),
                                  blurRadius: 36,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              color: AppTheme.white,
                              size: 32,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            _localizations.appName,
                            style: AppTextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryText(context),
                              letterSpacing: 0,
                              fontFamily: 'Poppins',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _localizations.createYourAccount,
                            style: AppTextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: AppColors.mutedText(context),
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  // Signup card with Glassmorphism
                  SlideTransition(
                    position: _offsetAnimation,
                    child: FadeTransition(
                      opacity: _opacityAnimation,
                      child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // First Name field
                                SlideTransition(
                                  position: _fieldAnimations[0],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[0],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.firstName,
                                      controller: _firstController,
                                      icon: Icons.person_outline,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Middle Name field
                                SlideTransition(
                                  position: _fieldAnimations[1],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[1],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.middleName,
                                      controller: _middleController,
                                      icon: Icons.person_outline,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Last Name field
                                SlideTransition(
                                  position: _fieldAnimations[2],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[2],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.lastName,
                                      controller: _lastController,
                                      icon: Icons.person_outline,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Email field
                                SlideTransition(
                                  position: _fieldAnimations[3],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[3],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.emailAddress,
                                      controller: _emailController,
                                      keyboardType: TextInputType.emailAddress,
                                      icon: Icons.email_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Contact field
                                SlideTransition(
                                  position: _fieldAnimations[4],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[4],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.contactNumber,
                                      controller: _contactController,
                                      keyboardType: TextInputType.phone,
                                      icon: Icons.phone_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Address field
                                SlideTransition(
                                  position: _fieldAnimations[5],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[5],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.address,
                                      controller: _addressController,
                                      keyboardType: TextInputType.streetAddress,
                                      icon: Icons.location_on_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Password field
                                SlideTransition(
                                  position: _fieldAnimations[6],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[6],
                                    child: _buildAnimatedPasswordField(),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Confirm Password field
                                SlideTransition(
                                  position: _fieldAnimations[7],
                                  child: FadeTransition(
                                    opacity: _fieldFadeAnimations[7],
                                    child: _buildAnimatedInputField(
                                      label: _localizations.confirmPassword,
                                      controller: _confirmController,
                                      obscureText: true,
                                      icon: Icons.lock_outline,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                // Create Account button
                                _buildCreateAccountButton(),
                                const SizedBox(height: 24),
                                // Divider
                                Row(
                                  children: [
                                    Expanded(
                                      child: Divider(
                                        color: AppTheme.grey300,
                                        thickness: 1,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Text(
                                        _localizations.orDivider,
                                        style: AppTextStyle(
                                          color: AppColors.mutedText(context),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        color: AppTheme.grey300,
                                        thickness: 1,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                // Sign in link
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _localizations.alreadyHaveAccount,
                                      style: AppTextStyle(
                                        color: AppColors.mutedText(context),
                                        fontSize: 14,
                                        fontFamily: 'Poppins',
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.of(context).pop(),
                                      child: Text(
                                        _localizations.signIn,
                                        style: AppTextStyle(
                                          color: AppColors.actionBright(context),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                      ),
                    ),
                  ),
                  SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedInputField({
    required String label,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    required IconData icon,
    bool obscureText = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.inputFill(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscureText,
            decoration: InputDecoration(
              hintText: label,
              hintStyle: AppTextStyle(
                color: AppColors.mutedText(context),
                fontSize: 14,
                fontWeight: FontWeight.w400,
                fontFamily: 'Poppins',
              ),
              prefixIcon: Icon(
                icon,
                color: AppColors.mutedText(context),
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
            style: AppTextStyle(
              color: AppColors.primaryText(context),
              fontSize: 14,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _localizations.password,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.inputFill(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: TextField(
            controller: _passwordController,
            obscureText: _obscure,
            decoration: InputDecoration(
              hintText: _localizations.password,
              hintStyle: AppTextStyle(
                color: AppColors.mutedText(context),
                fontSize: 14,
                fontWeight: FontWeight.w400,
                fontFamily: 'Poppins',
              ),
              prefixIcon: Icon(
                Icons.lock_outline,
                color: AppColors.mutedText(context),
                size: 20,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.mutedText(context),
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
            style: AppTextStyle(
              color: AppColors.primaryText(context),
              fontSize: 14,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCreateAccountButton() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.action(context).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.action(context),
          foregroundColor: AppTheme.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          elevation: 0,
        ),
        child: Text(
          _localizations.createAccount,
          style: const AppTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            fontFamily: 'Poppins',
            color: AppTheme.white,
          ),
        ),
      ),
    );
  }

}
