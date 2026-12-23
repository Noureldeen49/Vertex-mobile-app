import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthMode { signIn, register }

class _AuthScreenState extends State<AuthScreen> {
  _AuthMode mode = _AuthMode.signIn;
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final phone = TextEditingController();
  final confirmation = TextEditingController();
  bool hideConfirmation = true;
  Role role = Role.player;
  bool busy = false, hidden = true;
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void change(_AuthMode value) => setState(() {
    mode = value;
    error = null;
  });

  Future<void> submit([Role? demo]) async {
    if (busy || (demo == null && !form.currentState!.validate())) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.repo case final VertexDemoSession session when demo != null) {
        await session.openDemo(demo);
      } else if (mode == _AuthMode.register) {
        await widget.repo.register(
          name.text,
          email.text,
          password.text,
          role,
          phone.text,
        );
      } else {
        await widget.repo.login(email.text, password.text);
      }
    } on VertexException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registering = mode == _AuthMode.register;
    final baseTheme = Theme.of(context);
    final authErrorColor = const Color(0xFFFF8A80);
    final darkInputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: white.withValues(alpha: 0.30)),
    );
    final authTheme = baseTheme.copyWith(
      colorScheme: baseTheme.colorScheme.copyWith(
        primary: brandLime,
        onPrimary: deepGreen,
        surface: deepGreen,
        onSurface: white,
        onSurfaceVariant: white.withValues(alpha: 0.80),
        error: authErrorColor,
      ),
      textTheme: baseTheme.textTheme.apply(
        bodyColor: white,
        displayColor: white,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: brandLime,
        selectionColor: brandLime.withValues(alpha: 0.30),
        selectionHandleColor: brandLime,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: deepGreen.withValues(alpha: 0.44),
        labelStyle: TextStyle(color: white.withValues(alpha: 0.82)),
        floatingLabelStyle: const TextStyle(
          color: brandLime,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: TextStyle(color: white.withValues(alpha: 0.56)),
        suffixIconColor: white.withValues(alpha: 0.82),
        errorStyle: TextStyle(
          color: authErrorColor,
          fontWeight: FontWeight.w600,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: darkInputBorder,
        enabledBorder: darkInputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: brandLime, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: authErrorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: authErrorColor, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandGreen,
          foregroundColor: white,
          disabledBackgroundColor: brandGreen.withValues(alpha: 0.45),
          disabledForegroundColor: white.withValues(alpha: 0.65),
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandLime,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: white,
          minimumSize: const Size(48, 44),
          side: BorderSide(color: white.withValues(alpha: 0.34)),
          backgroundColor: deepGreen.withValues(alpha: 0.28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      dividerTheme: DividerThemeData(color: white.withValues(alpha: 0.18)),
    );
    Widget buildAuthCard(bool wide) => ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: deepGreen.withValues(alpha: 0.50),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: white.withValues(alpha: 0.18)),
          ),
          padding: EdgeInsets.all(wide ? 28 : 20),
          child: Theme(
            data: authTheme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  mode == _AuthMode.register
                      ? 'Create an account'
                      : 'Welcome back',
                  style: authTheme.textTheme.headlineMedium!.copyWith(
                    color: white,
                  ),
                ),
                const SizedBox(height: 14),
                Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (mode == _AuthMode.register) ...[
                        TextFormField(
                          controller: name,
                          textCapitalization: TextCapitalization.words,
                          style: const TextStyle(color: white),
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                          ),
                          validator: accountNameError,
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<Role>(
                          initialValue: role,
                          dropdownColor: deepGreen,
                          iconEnabledColor: white.withValues(alpha: 0.82),
                          style: const TextStyle(color: white, fontSize: 16),
                          decoration: const InputDecoration(
                            labelText: 'Account type',
                          ),
                          items: [
                            for (final type in [Role.player, Role.owner])
                              DropdownMenuItem(
                                value: type,
                                child: Text(
                                  type.label,
                                  style: const TextStyle(color: white),
                                ),
                              ),
                          ],
                          onChanged: busy
                              ? null
                              : (value) => setState(() => role = value!),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (registering) ...[
                        TextFormField(
                          controller: phone,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(color: white),
                          autofillHints: const [AutofillHints.telephoneNumber],
                          decoration: const InputDecoration(
                            labelText: 'Phone number',
                          ),
                          validator: phoneError,
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: white),
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                        ),
                        validator: emailError,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: password,
                        obscureText: hidden,
                        style: const TextStyle(color: white),
                        onFieldSubmitted: registering ? null : (_) => submit(),
                        autofillHints: [
                          mode == _AuthMode.register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: hidden ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: mode == _AuthMode.register
                            ? passwordError
                            : requiredText,
                      ),
                      if (registering) ...[
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: confirmation,
                          obscureText: hideConfirmation,
                          style: const TextStyle(color: white),
                          onFieldSubmitted: (_) => submit(),
                          decoration: InputDecoration(
                            labelText: 'Confirm password',
                            suffixIcon: IconButton(
                              tooltip: hideConfirmation
                                  ? 'Show confirmation'
                                  : 'Hide confirmation',
                              onPressed: () => setState(
                                () => hideConfirmation = !hideConfirmation,
                              ),
                              icon: Icon(
                                hideConfirmation
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) =>
                              requiredText(value) ??
                              (value == password.text
                                  ? null
                                  : 'Passwords do not match'),
                        ),
                      ],
                      if (mode == _AuthMode.signIn)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: busy
                                ? null
                                : () => openPage<void>(
                                    context,
                                    ResetPasswordScreen(
                                      repo: widget.repo,
                                      initialEmail: email.text,
                                    ),
                                  ),
                            child: const Text('Forgot password?'),
                          ),
                        ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(
                          mode == _AuthMode.register ? 'Register' : 'Sign in',
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => change(
                          registering ? _AuthMode.signIn : _AuthMode.register,
                        ),
                  child: Text(
                    registering ? 'Back to sign in' : 'Create an account',
                  ),
                ),
                if (widget.repo.sessionMessage case final restriction?) ...[
                  const SizedBox(height: 10),
                  Text(
                    restriction,
                    style: TextStyle(
                      color: authErrorColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: TextStyle(
                      color: authErrorColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(
                      color: brandLime,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                if (widget.repo is VertexDemoSession) ...[
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 4),
                  const Text(
                    'Try a demo account',
                    style: TextStyle(color: white, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 7,
                    runSpacing: 5,
                    children: [
                      for (final entry in Role.values)
                        OutlinedButton(
                          onPressed: busy ? null : () => submit(entry),
                          child: Text(entry.label),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Demo changes reset when the app restarts.',
                    style: TextStyle(
                      fontSize: 12,
                      color: white.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: deepGreen,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _LoginBackground(),
          SafeArea(
            child: Stack(
              children: [
                LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 860;
                final brandHeader = _AuthBrandHero(wide: wide);
                final authCard = buildAuthCard(wide);
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 40 : 18,
                    vertical: wide ? 32 : 20,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - (wide ? 64 : 40))
                          .clamp(0, double.infinity),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide ? 1040 : 460),
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 11,
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 36),
                                      child: brandHeader,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 9,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: authCard,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  brandHeader,
                                  const SizedBox(height: 20),
                                  authCard,
                                ],
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
                const Positioned(
                  top: 8,
                  right: 12,
                  child: ThemeToggleButton(color: white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBackground extends StatelessWidget {
  const _LoginBackground();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        'assets/branding/login-background.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [deepGreen, brandGreen],
            ),
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.45, 1.0],
            colors: [
              deepGreen.withValues(alpha: 0.46),
              deepGreen.withValues(alpha: 0.28),
              deepGreen.withValues(alpha: 0.72),
            ],
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              deepGreen.withValues(alpha: 0.34),
              Colors.transparent,
              deepGreen.withValues(alpha: 0.18),
            ],
          ),
        ),
      ),
    ],
  );
}

class _AuthBrandHero extends StatelessWidget {
  const _AuthBrandHero({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Brand(height: wide ? 36 : 30, onDark: true),
        SizedBox(height: wide ? 28 : 16),
        const Text(
          'FOOTBALL  /  PADEL',
          style: TextStyle(
            color: brandLime,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Make time for the game.',
          style: (wide ? textTheme.displaySmall! : textTheme.headlineMedium!)
              .copyWith(color: white, height: 1.08),
        ),
        if (wide) ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              'Reserve pitches and courts across Egypt or manage your venues and schedules in one place.',
              style: textTheme.bodyLarge!.copyWith(
                color: white.withValues(alpha: 0.86),
                height: 1.45,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  bool busy = false;

  Future<void> verify() async {
    setState(() => busy = true);
    try {
      await widget.repo.verifyEmail();
    } on VertexException catch (e) {
      if (mounted) message(context, e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resend(LiveVertexSession session) async {
    setState(() => busy = true);
    try {
      await runAction(
        context,
        session.resendVerification,
        'Verification email sent.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Verify email',
    children: [
      const Align(alignment: Alignment.centerLeft, child: Brand()),
      const SizedBox(height: 16),
      EmptyState(
        icon: Icons.mark_email_unread_outlined,
        title: 'Verify your email address',
        body: widget.repo is LiveVertexSession
            ? 'Open the link sent to ${widget.repo.account?.email ?? ''}, then check your verification here.'
            : 'Account awaiting verification for ${widget.repo.account?.email ?? ''}. Use the local verification action to continue.',
        action: FilledButton(
          onPressed: busy ? null : verify,
          child: Text(
            widget.repo is LiveVertexSession
                ? 'Check verification'
                : 'Verify in demo',
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (widget.repo.sessionMessage case final notice?) ...[
        Text(
          notice,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: 8),
      ],
      if (busy) ...[
        LinearProgressIndicator(color: context.vxAccent),
        const SizedBox(height: 8),
      ],
      if (widget.repo case final LiveVertexSession session)
        TextButton(
          onPressed: busy ? null : () => resend(session),
          child: const Text('Resend verification email'),
        ),
      OutlinedButton(
        onPressed: busy ? null : () => runAction(context, widget.repo.logout),
        child: const Text('Sign out'),
      ),
    ],
  );
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.repo,
    this.initialEmail = '',
  });
  final VertexRepository repo;
  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final form = GlobalKey<FormState>();
  late final email = TextEditingController(text: widget.initialEmail);
  final password = TextEditingController();
  int step = 0;
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      if (step == 0) {
        final result = await widget.repo.requestReset(email.text);
        if (mounted) {
          setState(() => step = result == ResetDelivery.demoLink ? 1 : 3);
        }
      } else {
        await widget.repo.resetPassword(email.text, password.text);
        if (mounted) {
          Navigator.pop(context);
          message(context, 'Password updated. Sign in with your new password.');
        }
      }
    } on VertexException catch (e) {
      if (mounted) message(context, e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Reset password',
    maxWidth: 520,
    children: [
      const Align(alignment: Alignment.centerLeft, child: Brand()),
      const SizedBox(height: 16),
      if (step == 1 || step == 3)
        EmptyState(
          icon: Icons.mail_outline,
          title: 'Password reset requested',
          body: step == 1
              ? 'Open the local link to simulate email delivery. The link expires in 30 minutes.'
              : 'If the account exists, check the inbox for a reset link.',
          action: step == 1
              ? FilledButton(
                  onPressed: () => setState(() => step = 2),
                  child: const Text('Open demo reset link'),
                )
              : null,
        )
      else
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                step == 0
                    ? 'Enter your registered email.'
                    : 'Choose a new password.',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (step == 0)
                TextFormField(
                  controller: email,
                  validator: emailError,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email address'),
                )
              else
                TextFormField(
                  controller: password,
                  obscureText: true,
                  validator: passwordError,
                  decoration: const InputDecoration(labelText: 'New password'),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(
                  step == 0 ? 'Request reset link' : 'Save new password',
                ),
              ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
    ],
  );
}
