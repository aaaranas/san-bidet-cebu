import '../../core/ui.dart';
import '../../widgets/brand.dart';
import '../../widgets/motion.dart';

typedef DockItem = ({IconData icon, IconData on, String label});

/// The app's navigation: a dark bar that floats over the page on phones and
/// stands at the side on wide screens.
class Dock extends StatelessWidget {
  const Dock({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
    this.vertical = false,
  });

  final List<DockItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final bool vertical;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        // Labels in a bar this size can only grow so far.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: vertical ? _side(context) : _bottom(context),
        ),
      );

  Widget _bottom(BuildContext context) {
    final half = (items.length + 1) ~/ 2;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(Insets.md, 0, Insets.md, Insets.md),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Material(
            color: context.palette.dock,
            elevation: 10,
            shadowColor: const Color(0x800B1838),
            borderRadius: BorderRadius.circular(30),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  for (final (i, item) in items.indexed) ...[
                    if (i == half) _AddButton(onAdd),
                    Expanded(child: _item(context, i, item)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _side(BuildContext context) => Material(
        color: context.palette.dock,
        child: SafeArea(
          right: false,
          child: SizedBox(
            width: 104,
            height: double.infinity,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: Insets.lg),
              child: Column(
                children: [
                  Semantics(
                    label: 'SanBidet Cebu',
                    child: const BrandMark(size: 52),
                  ),
                  const SizedBox(height: Insets.xl),
                  for (final (i, item) in items.indexed) ...[
                    SizedBox(
                      width: double.infinity,
                      child: _item(context, i, item),
                    ),
                    const SizedBox(height: Insets.sm),
                  ],
                  const SizedBox(height: Insets.sm),
                  _AddButton(onAdd),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _item(BuildContext context, int i, DockItem item) {
    final on = i == selected;
    final color = on ? Colors.white : const Color(0xFFB4C0DC);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: Pressable(
          depth: 0.08,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: context.motion(260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: on ? 0.14 : 0),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(on ? item.on : item.icon, size: 23, color: color),
                  const SizedBox(height: 3),
                  Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: context.texts.labelSmall?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Pressable(
          depth: 0.1,
          child: IconButton(
            tooltip: 'Add a bidet',
            onPressed: onPressed,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppPalette.ink,
              fixedSize: const Size.square(54),
            ),
            icon: const Icon(Icons.add_rounded, size: 30),
          ),
        ),
      );
}
