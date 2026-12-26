import '../core/ui.dart';

/// The app icon. Decorative: the name is always next to it or in a label.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Image.asset(
          'assets/brand/mark.png',
          width: size,
          height: size,
          filterQuality: FilterQuality.medium,
        ),
      );
}

/// The name: lighter and tighter than the headings around it.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: 'SanBidet Cebu',
        excludeSemantics: true,
        child: Text(
          'SanBidet Cebu',
          style: TextStyle(
            fontFamily: 'Red Hat Display',
            fontWeight: FontWeight.w600,
            fontSize: size,
            height: 1.25,
            letterSpacing: size * -0.045,
            color: context.colors.onSurface,
          ),
        ),
      );
}
