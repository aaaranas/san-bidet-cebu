import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../state/bidet_store.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Saved')),
        body: ListenableBuilder(
          listenable: Listenable.merge(
            [context.store, context.saved, context.location],
          ),
          builder: (context, _) {
            if (context.store.status == StoreStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            // Listings taken down since they were saved drop out by themselves.
            final results = withDistance(
              context,
              context.store.bidets.where((b) => context.saved.contains(b.id)),
            )..sort((a, b) => a.meters == null
                ? a.bidet.placeName.compareTo(b.bidet.placeName)
                : a.meters!.compareTo(b.meters!));

            if (results.isEmpty) {
              return EmptyState(
                icon: Icons.bookmark_outline,
                title: 'Keep your go-to spots here',
                message: 'Tap the bookmark on any bidet. No account needed, and '
                    'they stay available offline.',
                action: FilledButton(
                  onPressed: () => context.go(Routes.explore),
                  child: const Text('Explore the map'),
                ),
              );
            }
            return ListView(
              padding: EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg,
                  context.bottomInset + Insets.lg),
              children: [
                for (final r in results)
                  ContentColumn(
                    child: BidetTile(
                      bidet: r.bidet,
                      meters: r.meters,
                      trailing: SaveButton(r.bidet),
                      onTap: () => context.push(Routes.bidet(r.bidet.id)),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
