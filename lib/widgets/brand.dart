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

/// "SanBidet Cebu" in the brand font, whose i is dotted with a water drop.
/// That font is for the name only.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 28, this.color});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(
          'SanBidet Cebu',
          style: TextStyle(
            fontFamily: 'SanBidet',
            fontWeight: FontWeight.w600,
            fontSize: size,
            height: 1.2,
            color: color ?? context.colors.primary,
          ),
        ),
      );
}
