import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/access/access_control_service.dart';
import '../../../../core/services/phone_login_service.dart';
import '../../../../core/services/subscription_service.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import '../widgets/auth_form.dart';
import 'email_verification_page.dart';

/// Sign up in two short steps: who you are, then how you sign in.
class SignupPage extends StatefulWidget {
  const SignupPage({super.key, @visibleForTesting this.createAccount});

  /// Replaces the calls to Firebase in tests.
  final Future<void> Function()? createAccount;

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _firstController = TextEditingController();
  final _middleController = TextEditingController();
  final _lastController = TextEditingController();
  final _addressController = TextEditingController();
  final _emailController = TextEditingController();
  final _contactController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _localizations = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );

  bool _loginStep = false;
  bool _busy = false;
  bool _obscure = true;
  bool _showErrors = false;
  bool _emailInUse = false;

  /// Set once Firebase has the account, so trying again after a failed profile
  /// write does not end in "email already in use".
  User? _createdUser;

  @override
  void dispose() {
    _scroll.dispose();
    for (final c in [
      _firstController,
      _middleController,
      _lastController,
      _addressController,
      _emailController,
      _contactController,
      _passwordController,
      _confirmController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _goTo({required bool loginStep}) {
    setState(() {
      _loginStep = loginStep;
      _showErrors = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  bool _validate() {
    if (_formKey.currentState!.validate()) return true;
    // From now on a message goes away as soon as the field is right.
    setState(() => _showErrors = true);
    return false;
  }

  void _continue() {
    if (_validate()) _goTo(loginStep: true);
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _emailInUse = false);
    if (!_validate()) return;
    setState(() => _busy = true);
    try {
      await (widget.createAccount ?? _createAccount)();
      if (!mounted) return;
      TextInput.finishAutofillContext();
      GlassyToast.show(context, _localizations.verificationEmailSent);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              EmailVerificationPage(email: _emailController.text.trim()),
        ),
      );
    } catch (e) {
      final code = e is FirebaseAuthException ? e.code : null;
      debugPrint('[ERROR] Sign up failed: ${code ?? e}');
      if (!mounted) return;
      if (code == 'email-already-in-use') {
        setState(() => _emailInUse = true);
        return;
      }
      GlassyToast.show(context, switch (code) {
        'invalid-email' => _localizations.invalidEmailAddress,
        'weak-password' => _localizations.passwordMinLength,
        'too-many-requests' => _localizations.resetTooMany,
        'network-request-failed' => _localizations.resetNoInternet,
        _ => _localizations.signupFailed,
      }, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAccount() async {
    final email = _emailController.text.trim();
    final contact = PhoneLoginService.normalize(_contactController.text)!;

    var currentUser = _createdUser;
    if (currentUser == null) {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: email,
            password: _passwordController.text,
          );
      currentUser = _createdUser = credential.user!;
      debugPrint('[DEBUG] User account created: ${currentUser.uid}');
    }

    AccessControlService.instance.clear();
    await SubscriptionService().clearAccessCache();
    try {
      await currentUser.getIdToken(true);
    } catch (e) {
      debugPrint('[ERROR] Token refresh after signup failed: $e');
    }

    final doc = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid);
    try {
      // Must satisfy creatingInactiveSubscription() in firestore.rules:
      // never write a paid subscriptionDate from the client. A non-null
      // subscriptionDate here was denied on create, so first-time shop
      // details (and every other write) failed hasActiveSubscription.
      await doc
          .set({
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
          })
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      // Firestore keeps the write and sends it when the network is back.
      debugPrint('[DEBUG] Profile write is waiting for the network');
    }
    await SubscriptionService.cacheTrialStartLocally(currentUser.uid);

    // Free Firebase email verification — must complete before app access.
    try {
      await currentUser.sendEmailVerification();
    } catch (e) {
      debugPrint('[ERROR] Failed to send verification email: $e');
    }
  }

  void _backToLogin() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_loginStep && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _goTo(loginStep: false);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold(context),
        body: AuthBackground(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final form = SafeArea(child: _buildForm());
              if (constraints.maxWidth < 1000) return form;
              return Row(
                children: [
                  Expanded(flex: 5, child: _buildBrandPanel()),
                  Expanded(flex: 6, child: form),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBrandPanel() => Container(
    height: double.infinity,
    padding: const EdgeInsets.all(32),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.action(context),
          AppColors.headerEnd(context),
          AppColors.primaryDark(context),
        ],
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLogo(112),
        const SizedBox(height: 24),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: _text(
            _localizations.appName,
            size: 42,
            weight: FontWeight.w900,
            color: AppTheme.white,
          ),
        ),
        const SizedBox(height: 8),
        _text(
          _localizations.backboneOfBusiness,
          size: 16,
          color: AppTheme.white.withValues(alpha: 0.85),
        ),
      ],
    ),
  );

  Widget _buildLogo(double size) => ClipOval(
    child: Image.asset(
      'assets/images/app_logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    ),
  );

  Widget _buildForm() => Stack(
    children: [
      Center(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
          child: RepaintBoundary(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              autovalidateMode: _showErrors
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._buildHeading(),
                    ...(_loginStep ? _buildLoginStep() : _buildPersonStep()),
                    const SizedBox(height: 12),
                    _buildSignInLink(),
                  ],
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
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.primaryText(context),
          ),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
        ),
      ),
    ],
  );

  List<Widget> _buildHeading() => [
    Center(child: _buildLogo(64)),
    const SizedBox(height: 14),
    _text(
      _localizations.createYourAccount,
      size: 22,
      weight: FontWeight.w700,
      color: AppColors.primaryText(context),
    ),
    const SizedBox(height: 18),
    Row(
      spacing: 6,
      children: [
        for (final on in [true, _loginStep])
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 5,
              decoration: BoxDecoration(
                color: on
                    ? AppColors.action(context)
                    : AppColors.border(context),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: _text(
            _loginStep
                ? _localizations.signupLoginDetails
                : _localizations.signupAboutYou,
            size: 15,
            weight: FontWeight.w600,
            color: AppColors.primaryText(context),
            align: TextAlign.start,
          ),
        ),
        const SizedBox(width: 8),
        _text(
          _localizations.signupStep.replaceFirst('{n}', _loginStep ? '2' : '1'),
          size: 12.5,
          color: AppColors.secondaryText(context),
        ),
      ],
    ),
    const SizedBox(height: 16),
  ];

  List<Widget> _buildPersonStep() => [
    AuthTextField(
      key: const ValueKey('signup-first'),
      controller: _firstController,
      label: _localizations.firstName,
      icon: Icons.person_outline,
      autofillHints: const [AutofillHints.givenName],
      textCapitalization: TextCapitalization.words,
      validator: (value) =>
          value!.trim().isEmpty ? _localizations.firstNameRequired : null,
    ),
    const SizedBox(height: 14),
    AuthTextField(
      key: const ValueKey('signup-middle'),
      controller: _middleController,
      label: _optional(_localizations.middleName),
      icon: Icons.person_outline,
      autofillHints: const [AutofillHints.middleName],
      textCapitalization: TextCapitalization.words,
    ),
    const SizedBox(height: 14),
    AuthTextField(
      key: const ValueKey('signup-last'),
      controller: _lastController,
      label: _optional(_localizations.lastName),
      icon: Icons.person_outline,
      autofillHints: const [AutofillHints.familyName],
      textCapitalization: TextCapitalization.words,
    ),
    const SizedBox(height: 14),
    AuthTextField(
      key: const ValueKey('signup-contact'),
      controller: _contactController,
      label: _localizations.contactNumber,
      icon: Icons.phone_outlined,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      validator: (value) => PhoneLoginService.normalize(value!) == null
          ? _localizations.enterValid10DigitPhone
          : null,
    ),
    const SizedBox(height: 14),
    AuthTextField(
      key: const ValueKey('signup-address'),
      controller: _addressController,
      label: _optional(_localizations.address),
      icon: Icons.location_on_outlined,
      keyboardType: TextInputType.streetAddress,
      autofillHints: const [AutofillHints.fullStreetAddress],
      textCapitalization: TextCapitalization.words,
      onSubmitted: _continue,
    ),
    const SizedBox(height: 22),
    AuthPrimaryButton(
      text: _localizations.signupContinue,
      onPressed: _continue,
    ),
  ];

  List<Widget> _buildLoginStep() {
    // The account keeps the email and password it was created with.
    final open = !_busy && _createdUser == null;
    void toggle() => setState(() => _obscure = !_obscure);
    return [
      AuthTextField(
        key: const ValueKey('signup-email'),
        controller: _emailController,
        label: _localizations.emailAddress,
        icon: Icons.mail_outline,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        enabled: open,
        helperText: _localizations.signupEmailNote,
        errorText: _emailInUse ? _localizations.signupEmailInUse : null,
        onChanged: (_) {
          if (_emailInUse) setState(() => _emailInUse = false);
        },
        validator: (value) =>
            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value!.trim())
            ? null
            : _localizations.invalidEmailAddress,
      ),
      const SizedBox(height: 14),
      AuthTextField(
        key: const ValueKey('signup-password'),
        controller: _passwordController,
        label: _localizations.password,
        icon: Icons.lock_outline,
        enabled: open,
        obscure: _obscure,
        onToggleObscure: toggle,
        validator: (value) =>
            value!.length < 6 ? _localizations.passwordMinLength : null,
      ),
      ValueListenableBuilder(
        valueListenable: _passwordController,
        builder: (context, value, _) => _buildStrength(value.text),
      ),
      const SizedBox(height: 14),
      AuthTextField(
        key: const ValueKey('signup-confirm'),
        controller: _confirmController,
        label: _localizations.confirmPassword,
        icon: Icons.lock_outline,
        enabled: open,
        obscure: _obscure,
        onToggleObscure: toggle,
        validator: (value) => value == _passwordController.text
            ? null
            : _localizations.passwordsDoNotMatch,
        onSubmitted: _submit,
      ),
      const SizedBox(height: 22),
      AuthPrimaryButton(
        text: _localizations.createAccount,
        onPressed: _submit,
        busy: _busy,
      ),
    ];
  }

  /// Advice only: six characters are enough to continue.
  Widget _buildStrength(String password) {
    if (password.isEmpty) return const SizedBox.shrink();
    final kinds = [
      RegExp(r'[a-z]'),
      RegExp(r'[A-Z]'),
      RegExp(r'\d'),
      RegExp(r'[^A-Za-z0-9]'),
    ].where((kind) => kind.hasMatch(password)).length;
    final (level, label, color) = switch (password.length) {
      >= 10 when kinds >= 3 => (
        3,
        _localizations.passwordStrong,
        AppColors.actionBright(context),
      ),
      >= 8 when kinds >= 2 => (
        2,
        _localizations.passwordGood,
        AppColors.actionBright(context),
      ),
      _ => (1, _localizations.passwordWeak, AppTheme.error),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          for (var i = 1; i <= 3; i++)
            Container(
              width: 28,
              height: 4,
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                color: i <= level ? color : AppColors.border(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          const SizedBox(width: 5),
          Expanded(
            child: _text(
              label,
              size: 12,
              color: AppColors.secondaryText(context),
              align: TextAlign.start,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInLink() => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      _text(
        _localizations.alreadyHaveAccount,
        size: 14,
        color: AppColors.secondaryText(context),
      ),
      TextButton(
        onPressed: _busy ? null : _backToLogin,
        child: _text(
          _localizations.signIn,
          size: 14,
          weight: FontWeight.w600,
          color: AppColors.actionBright(context),
        ),
      ),
    ],
  );

  String _optional(String label) => '$label (${_localizations.optional})';

  Widget _text(
    String text, {
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w400,
    TextAlign align = TextAlign.center,
  }) => Text(
    text,
    textAlign: align,
    style: AppTextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFamily: 'Poppins',
    ),
  );
}
