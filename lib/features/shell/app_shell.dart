import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../widgets/brand.dart';

/// Bottom bar on phones, side rail on wide screens.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Position of the shell branches in the router.
  static const _explore = 0, _saved = 1, _you = 2, _review = 3, _community = 4;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: context.session,
        builder: (context, _) {
          // `branch` is null for "Add", which opens a page over the shell.
          final items = <({int? branch, IconData icon, IconData on, String label})>[
            (branch: _explore, icon: Icons.map_outlined, on: Icons.map, label: 'Explore'),
            (branch: _community, icon: Icons.forum_outlined, on: Icons.forum, label: 'Community'),
            (branch: _saved, icon: Icons.bookmark_outline, on: Icons.bookmark, label: 'Saved'),
            (branch: null, icon: Icons.add_location_alt_outlined, on: Icons.add_location_alt, label: 'Add'),
            // Six do not fit across a phone. There it opens from "You".
            if (context.session.isAdmin && context.isWide)
              (branch: _review, icon: Icons.fact_check_outlined, on: Icons.fact_check, label: 'Review'),
            (branch: _you, icon: Icons.person_outline, on: Icons.person, label: 'You'),
          ];
          final index = items.indexWhere((i) => i.branch == shell.currentIndex);
          final selected = index < 0 ? items.length - 1 : index;

          void go(int i) {
            final branch = items[i].branch;
            if (branch == null) {
              context.push(Routes.add);
            } else {
              shell.goBranch(branch,
                  initialLocation: branch == shell.currentIndex);
            }
          }

          if (!context.isWide) {
            return Scaffold(
              body: shell,
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: context.colors.outlineVariant),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: selected,
                  onDestinationSelected: go,
                  destinations: [
                    for (final i in items)
                      NavigationDestination(
                        icon: Icon(i.icon),
                        selectedIcon: Icon(i.on),
                        label: i.label,
                      ),
                  ],
                ),
              ),
            );
          }

          return Scaffold(
            body: Row(
              children: [
                SafeArea(
                  right: false,
                  child: NavigationRail(
                    selectedIndex: selected,
                    onDestinationSelected: go,
                    labelType: NavigationRailLabelType.all,
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Insets.md),
                      child: Semantics(
                        label: 'SanBidet Cebu',
                        child: const BrandMark(),
                      ),
                    ),
                    destinations: [
                      for (final i in items)
                        NavigationRailDestination(
                          icon: Icon(i.icon),
                          selectedIcon: Icon(i.on),
                          label: Text(i.label),
                          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                        ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: shell),
              ],
            ),
          );
        },
      );
}
