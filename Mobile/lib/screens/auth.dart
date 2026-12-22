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
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final registering = mode == _AuthMode.register;
    final visual = _WelcomeVisual(height: wide ? 524 : 254);
    final panel = Padding(
      padding: EdgeInsets.all(wide ? 32 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            mode == _AuthMode.register ? 'Create an account' : 'Welcome back',
            style: Theme.of(context).textTheme.headlineMedium,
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
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: accountNameError,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<Role>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Account type',
                    ),
                    items: [
                      for (final type in [Role.player, Role.owner])
                        DropdownMenuItem(value: type, child: Text(type.label)),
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
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email address'),
                  validator: emailError,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: password,
                  obscureText: hidden,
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
            child: Text(registering ? 'Back to sign in' : 'Create an account'),
          ),
          if (widget.repo.sessionMessage case final restriction?) ...[
            const SizedBox(height: 10),
            Text(
              restriction,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (widget.repo is VertexDemoSession) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 4),
            const Text(
              'Try a demo account',
              style: TextStyle(fontWeight: FontWeight.w800),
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
            const Text(
              'Demo changes reset when the app restarts.',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
        ],
      ),
    );
    return Scaffold(
      backgroundColor: white,
      body: SafeArea(
        child: PageBody(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            const Align(alignment: Alignment.centerLeft, child: Brand()),
            const SizedBox(height: 20),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 9, child: panel),
                  const SizedBox(width: 24),
                  Expanded(flex: 11, child: visual),
                ],
              )
            else
              panel,
          ],
        ),
      ),
    );
  }
}

class _WelcomeVisual extends StatelessWidget {
  const _WelcomeVisual({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const VenueImage(
            photo: FieldPhoto.asset('assets/venues/district.jpg'),
            sport: Sport.football,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [deepGreen.withValues(alpha: .92), Colors.transparent],
              ),
            ),
          ),
          Positioned(
            bottom: 22,
            left: 22,
            right: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FOOTBALL  /  PADEL',
                  style: TextStyle(
                    color: brandLime,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Make time for the game.',
                  style: Theme.of(context).textTheme.displaySmall!
                      .copyWith(color: white),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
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
