import 'package:go_router/go_router.dart';
import 'package:url_launcher/link.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/auth_repository.dart';
import '../../data/bidet_repository.dart';
import '../../data/models/bidet.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/water.dart';

/// The user's own page: what they have added and where each one stands.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('You')),
        body: ListenableBuilder(
          listenable: context.session,
          builder: (context, _) {
            final session = context.session;
            if (!session.isReady) {
              return const Center(child: CircularProgressIndicator());
            }
            final user = session.user;
            return user == null
                ? const _SignedOut()
                // Keyed so that switching accounts starts afresh.
                : _Contributions(key: ValueKey(user.id), user: user);
          },
        ),
      );
}

class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) => EmptyState(
        art: const WaterOrb(level: 0.62, size: 132),
        icon: Icons.volunteer_activism_outlined,
        title: 'Help map Cebu',
        message: 'You can browse, save and get directions without an account. '
            'Sign in to add bidets, rate them and confirm they still work.',
        action: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => context.push(Routes.signup),
                child: const Text('Create an account'),
              ),
            ),
            const SizedBox(height: Insets.sm),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => context.push(Routes.login),
                child: const Text('Sign in'),
              ),
            ),
            const SizedBox(height: Insets.lg),
            const _BuiltBy(),
            // Clear of the dock on phones.
            SizedBox(height: context.bottomInset),
          ],
        ),
      );
}

/// Credits the maker, with a link to their site.
class _BuiltBy extends StatelessWidget {
  const _BuiltBy();

  static final _site = Uri.parse('https://andre-milan-aranas.vercel.app');

  @override
  Widget build(BuildContext context) => Link(
        uri: _site,
        target: LinkTarget.blank,
        builder: (context, open) => TextButton(
          onPressed: open,
          child: const Text('Built by Andre Milan Arañas'),
        ),
      );
}

class _Contributions extends StatefulWidget {
  const _Contributions({super.key, required this.user});

  final AppUser user;

  @override
  State<_Contributions> createState() => _ContributionsState();
}

class _ContributionsState extends State<_Contributions> {
  List<Bidet>? _mine;
  int _rated = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.repo;
    try {
      final (mine, rated) = await (
        repo.fetchMine(widget.user.id),
        repo.fetchRatedIds(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _mine = mine;
        _rated = rated.length;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Opens a page and picks up whatever changed there.
  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) await _load();
  }

  Future<void> _withdraw(Bidet bidet) async {
    final yes = await confirmDialog(
      context,
      title: 'Remove this submission?',
      message: '"${bidet.placeName}" will be deleted. This cannot be undone.',
      confirm: 'Remove',
      danger: true,
    );
    if (!yes || !mounted) return;
    try {
      await context.repo.delete(bidet.id);
      if (mounted) toast(context, 'Submission removed.');
    } catch (e) {
      if (mounted) {
        toast(context, e is BidetFailure ? e.message : 'Could not remove it.');
      }
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    final live =
        mine?.where((b) => b.status == BidetStatus.approved).length ?? 0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg,
            context.bottomInset + Insets.xl),
        children: [
          ContentColumn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Profile(
                  widget.user.displayName,
                  live: mine == null ? null : live,
                  rated: _rated,
                ),
                const SizedBox(height: Insets.xl),
                if (widget.user.isAdmin && !context.isWide) ...[
                  OutlinedButton.icon(
                    onPressed: () => context.go(Routes.review),
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Review submissions'),
                  ),
                  const SizedBox(height: Insets.xl),
                ],
                SectionTitle(
                  'Bidets you added',
                  trailing: TextButton.icon(
                    onPressed: () => _open(Routes.add),
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ),
                const SizedBox(height: Insets.sm),
                if (_failed)
                  Notice(
                    tone: Tone.danger,
                    message: 'Could not load what you added.',
                    action: OutlinedButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  )
                else if (mine == null)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(Insets.xl),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (mine.isEmpty)
                  const Notice(
                    icon: Icons.add_location_alt_outlined,
                    message: 'Nothing yet. The next mall, café or terminal you '
                        'visit might be missing from the map.',
                  )
                else
                  for (final b in mine)
                    _Submission(
                      b,
                      onOpen: () => _open(Routes.bidet(b.id)),
                      onEdit: () => _open(Routes.editBidet(b.id)),
                      onRemove: () => _withdraw(b),
                    ),
                const SizedBox(height: Insets.xl),
                const Center(child: _BuiltBy()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in and what they have given the map so far.
class _Profile extends StatelessWidget {
  const _Profile(this.name, {required this.live, required this.rated});

  final String name;

  /// Null until loaded.
  final int? live;
  final int rated;

  @override
  Widget build(BuildContext context) {
    Widget stat(int n, String label) => MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RollingNumber(
                n.toDouble(),
                style: context.texts.displaySmall
                    ?.copyWith(color: Colors.white),
              ),
              Text(label,
                  style: context.texts.labelMedium?.copyWith(color: AppPalette.onDock)),
            ],
          ),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Insets.xl),
      decoration: BoxDecoration(
        color: context.palette.dock,
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name,
              style:
                  context.texts.headlineMedium?.copyWith(color: Colors.white)),
          const SizedBox(height: Insets.lg),
          Wrap(
            spacing: Insets.xxl,
            runSpacing: Insets.md,
            children: [
              stat(live ?? 0, 'on the map'),
              stat(rated, 'rated'),
            ],
          ),
          const SizedBox(height: Insets.lg),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: AppPalette.onDock, width: 1.5),
            ),
            onPressed: context.session.signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _Submission extends StatelessWidget {
  const _Submission(
    this.bidet, {
    required this.onOpen,
    required this.onEdit,
    required this.onRemove,
  });

  final Bidet bidet;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (bidet.status) {
      BidetStatus.pending => (
          Icons.schedule,
          'Waiting for review',
          context.palette.soon
        ),
      BidetStatus.approved => (
          Icons.check_circle_outline,
          'On the map',
          context.palette.open
        ),
      BidetStatus.rejected => (
          Icons.error_outline,
          'Needs a fix',
          context.colors.error
        ),
    };
    final published = bidet.status == BidetStatus.approved;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TypeBadge(bidet.type),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bidet.placeName, style: context.texts.titleMedium),
                        Text(bidet.floor, style: context.texts.bodySmall),
                        const SizedBox(height: Insets.xs),
                        Fact(icon, label, color: color, strong: true),
                      ],
                    ),
                  ),
                ],
              ),
              if (bidet.rejectionReason != null) ...[
                const SizedBox(height: Insets.md),
                Text(
                  'Moderator: ${bidet.rejectionReason}',
                  style: context.texts.bodyMedium,
                ),
              ],
              if (!published) ...[
                const SizedBox(height: Insets.sm),
                Wrap(
                  spacing: Insets.sm,
                  children: [
                    OutlinedButton(
                      onPressed: onEdit,
                      child: Text(bidet.status == BidetStatus.rejected
                          ? 'Fix and resend'
                          : 'Edit'),
                    ),
                    TextButton(
                      onPressed: onRemove,
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
