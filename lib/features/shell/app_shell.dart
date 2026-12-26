import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import 'dock.dart';

/// The main pages and the [Dock] that moves between them.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Position of the shell branches in the router.
  static const _explore = 0, _saved = 1, _you = 2, _review = 3, _community = 4;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: context.session,
        builder: (context, _) {
          final items = <(int, DockItem)>[
            (_explore, (icon: Icons.map_outlined, on: Icons.map, label: 'Explore')),
            (_community, (icon: Icons.forum_outlined, on: Icons.forum, label: 'Community')),
            // No room for a fifth on a phone. There it opens from "You".
            if (context.session.isAdmin && context.isWide)
              (_review, (icon: Icons.fact_check_outlined, on: Icons.fact_check, label: 'Review')),
            (_saved, (icon: Icons.bookmark_outline, on: Icons.bookmark, label: 'Saved')),
            (_you, (icon: Icons.person_outline, on: Icons.person, label: 'You')),
          ];
          final index = items.indexWhere((i) => i.$1 == shell.currentIndex);
          final dock = Dock(
            vertical: context.isWide,
            items: [for (final i in items) i.$2],
            selected: index < 0 ? items.length - 1 : index,
            onAdd: () => context.push(Routes.add),
            onSelect: (i) => shell.goBranch(
              items[i].$1,
              initialLocation: items[i].$1 == shell.currentIndex,
            ),
          );
          return context.isWide
              ? Scaffold(
                  body: Row(children: [dock, Expanded(child: shell)]),
                )
              // The page runs on underneath. Its bottom padding is the dock.
              : Scaffold(
                  extendBody: true,
                  body: shell,
                  bottomNavigationBar: dock,
                );
        },
      );
}
