import 'package:material_ui/material_ui.dart';

import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import 'auth.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  Widget build(BuildContext context) {
    final user = repo.account;
    if (user == null) return const SizedBox.shrink();
    final initial = user.name.trim().isEmpty
        ? '?'
        : user.name.trim().characters.first.toUpperCase();
    return PageBody(
      maxWidth: 720,
      children: [
        const SectionHeading('Your account'),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: context.vxSoftGreen,
                  foregroundColor: context.vxAccent,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        user.email,
                        style: TextStyle(color: context.vxMuted),
                      ),
                      Text(
                        user.phone.isEmpty
                            ? 'Add your phone number in Edit profile.'
                            : user.phone,
                      ),
                      const SizedBox(height: 5),
                      Tag(user.role.label, icon: Icons.verified_user_outlined),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit profile'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage<void>(context, _EditProfile(repo: repo)),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Reset password'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage<void>(
                  context,
                  ResetPasswordScreen(repo: repo, initialEmail: user.email),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.notifications_none),
                title: const Text('Notifications'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    openPage<void>(context, NotificationsScreen(repo: repo)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => runAction(context, repo.logout),
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}

class _EditProfile extends StatefulWidget {
  const _EditProfile({required this.repo});
  final VertexRepository repo;

  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.repo.account?.name ?? '');
  late final phone = TextEditingController(text: widget.repo.account?.phone ?? '');
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await runAction(context, () async {
        await widget.repo.updateProfile(name.text, phone.text);
        if (mounted) Navigator.pop(context);
      }, 'Profile updated.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Edit profile',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: name,
              validator: accountNameError,
              decoration: const InputDecoration(labelText: 'Full name'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: phone,
              validator: phoneError,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(busy ? 'Saving…' : 'Save profile'),
            ),
          ],
        ),
      ),
    ],
  );
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
      final loading = live?.isLoading(DataFeed.inbox) ?? false;
      final error = live?.feedError(DataFeed.inbox);
      final notices = repo.notices;
      return SubPage(
        title: 'Notifications',
        children: [
          if (loading && notices.isEmpty)
            const LoadingState(label: 'Loading notifications…')
          else if (error != null && notices.isEmpty)
            EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load notifications',
              body: error,
            )
          else if (notices.isEmpty)
            const EmptyState(
              icon: Icons.notifications_none,
              title: 'You’re all caught up',
              body: 'Reservation updates and account notices will appear here.',
            )
          else ...[
            if (notices.any((notice) => !notice.read))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => runAction(context, repo.markRead),
                  child: const Text('Mark all as read'),
                ),
              ),
            for (final notice in notices) ...[
              Card(
                child: ListTile(
                  leading: Icon(
                    notice.read
                        ? Icons.notifications_none
                        : Icons.notifications_active_outlined,
                    color: context.vxAccent,
                  ),
                  title: Text(
                    notice.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${notice.body}\n${dateLabel(notice.createdAt)} · ${timeLabel(notice.createdAt)}',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      );
    },
  );
}
