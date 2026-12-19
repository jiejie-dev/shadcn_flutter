import 'dart:math' as math;

import 'package:shadcn_flutter/shadcn_flutter.dart';

/// WCAG relative contrast of two opaque sRGB colors.
double colorContrast(Color x, Color y) {
  final a = x.computeLuminance(), b = y.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}

/// For fixed backgrounds (swatches, illustrations) that cannot be adjusted.
Color foregroundOn(Color background) =>
    colorContrast(background, Colors.white) >=
            colorContrast(background, Colors.black)
        ? Colors.white
        : Colors.black;

// OKLab matrices from https://bottosson.github.io/posts/oklab/.
// Scaling both chromatic axes together changes OKLCH chroma at fixed hue.
class _Tone {
  final double lightness, a, b;
  const _Tone(this.lightness, this.a, this.b);

  factory _Tone.of(Color color) {
    double linear(double n) =>
        n <= .04045 ? n / 12.92 : math.pow((n + .055) / 1.055, 2.4).toDouble();
    double root(double n) => math.pow(n, 1 / 3).toDouble();
    final r = linear(color.r), g = linear(color.g), b = linear(color.b);
    final l = root(.4122214708 * r + .5363325363 * g + .0514459929 * b);
    final m = root(.2119034982 * r + .6806995451 * g + .1073969566 * b);
    final s = root(.0883024619 * r + .2817188376 * g + .6299787005 * b);
    return _Tone(
        .2104542553 * l + .793617785 * m - .0040720468 * s,
        1.9779984951 * l - 2.428592205 * m + .4505937099 * s,
        .0259040371 * l + .7827717662 * m - .808675766 * s);
  }

  Color at(double light) {
    double cube(double x) => x * x * x;
    int byte(double v) => (255 *
            (v <= .0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - .055))
        .round()
        .clamp(0, 255);
    final t = light.clamp(0.0, 1.0);
    double lo = 0, hi = 1;
    var result =
        Color.fromARGB(255, byte(cube(t)), byte(cube(t)), byte(cube(t)));
    for (var i = 0; i < 12; i++) {
      final c = i == 0 ? 1.0 : (lo + hi) / 2;
      final l = cube(t + c * (.3963377774 * a + .2158037573 * b));
      final m = cube(t - c * (.1055613458 * a + .0638541728 * b));
      final s = cube(t - c * (.0894841775 * a + 1.291485548 * b));
      final r = 4.0767416621 * l - 3.3077115913 * m + .2309699292 * s;
      final g = -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s;
      final blue = -.0041960863 * l - .7034186147 * m + 1.707614701 * s;
      if (r < -1e-6 ||
          g < -1e-6 ||
          blue < -1e-6 ||
          r > 1.000001 ||
          g > 1.000001 ||
          blue > 1.000001) {
        hi = c;
      } else {
        result = Color.fromARGB(255, byte(r), byte(g), byte(blue));
        if (i == 0) break;
        lo = c;
      }
    }
    return result;
  }

  // Search a bounded interval rather than stepping through hundreds of shades.
  Color fit(Color source, bool lighter, bool Function(Color) accepts) {
    if (accepts(source)) return source;
    var near = lightness, far = lighter ? 1.0 : 0.0;
    var best = at(far);
    for (var i = 0; i < 12; i++) {
      final mid = (near + far) / 2;
      final value = at(mid);
      if (accepts(value)) {
        best = value;
        far = mid;
      } else {
        near = mid;
      }
    }
    return best;
  }
}

/// A solid control and its opaque interaction states.
class ControlColors {
  /// Default surface.
  final Color fill;

  /// Text and icons shared by all three states.
  final Color foreground;

  /// Hovered surface.
  final Color hover;

  /// Pressed surface.
  final Color pressed;
  const ControlColors._(this.fill, this.foreground, this.hover, this.pressed);

  static ControlColors _states(Color fill, Color ink, List<Color> surfaces) {
    final tone = _Tone.of(fill);
    bool valid(Color c) =>
        colorContrast(c, ink) >= 4.5 &&
        surfaces.every((s) => colorContrast(c, s) >= 3);
    final direction = ink.computeLuminance() > fill.computeLuminance() ? -1 : 1;
    // Reverse near black/white and on bright yellow controls with dark ink.
    final target = tone.lightness + direction * .09;
    final sign = target > 0 && target < 1 && valid(tone.at(target))
        ? direction
        : -direction;
    for (var delta = .09; delta >= .001; delta /= 2) {
      final hover = tone.at(tone.lightness + sign * delta / 2);
      final pressed = tone.at(tone.lightness + sign * delta);
      if (valid(hover) && valid(pressed)) {
        return ControlColors._(fill, ink, hover, pressed);
      }
    }
    return ControlColors._(fill, ink, fill, fill);
  }
}

List<Color> _surfaces(ColorScheme s) =>
    [s.background, s.card, s.popover, s.secondary];

(Color, Color) _pair(ColorScheme scheme, Color source) {
  final dark = scheme.brightness == Brightness.dark;
  final tone = _Tone.of(source);
  final surfaces = _surfaces(scheme);
  bool visible(Color c) => surfaces.every((s) => colorContrast(c, s) >= 3);
  final ink = dark ? tone.at(.145) : Colors.white;
  // A yellow/lime seed can keep a more luminous fill with near-black ink.
  if (!dark &&
      tone.b > .10 &&
      tone.a < .035 &&
      source.computeLuminance() > .36) {
    final fill = tone.fit(source, false, visible);
    if (colorContrast(fill, Colors.black) >= 4.9) return (fill, Colors.black);
  }
  final fill =
      tone.fit(source, dark, (c) => visible(c) && colorContrast(c, ink) >= 4.8);
  return (fill, ink);
}

class _Palette {
  final ColorScheme scheme;
  _Palette(this.scheme);
  late final surfaces = _surfaces(scheme);
  late final primary =
      ControlColors._states(scheme.primary, scheme.primaryForeground, surfaces);
  late final danger = _danger();
  ControlColors _danger() {
    final (fill, ink) = _pair(scheme, scheme.destructive);
    return ControlColors._states(fill, ink, surfaces);
  }

  late final subtle = Color.alphaBlend(
      scheme.primary
          .withValues(alpha: scheme.brightness == Brightness.dark ? .17 : .10),
      scheme.card);
  late final text = _text(surfaces);
  late final subtleInk = _text([subtle, ...surfaces]);
  Color _text(List<Color> backgrounds) => _Tone.of(scheme.primary).fit(
      scheme.primary,
      scheme.brightness == Brightness.dark,
      (c) => backgrounds.every((s) => colorContrast(c, s) >= 4.5));
}

final _palettes = Expando<_Palette>();

/// Shared semantic roles for buttons, text, focus and soft selections.
extension InteractionColors on ColorScheme {
  _Palette get _palette => _palettes[this] ??= _Palette(this);

  /// Derives an accessible interactive palette, preserving the seed.
  ColorScheme withBrand(Color seed) {
    final source = Color(seed.toARGB32() | 0xff000000);
    final (fill, ink) = _pair(this, source);
    return copyWith(
        brand: () => source,
        primary: () => fill,
        primaryForeground: () => ink,
        ring: () => fill);
  }

  /// Opaque primary hover fill.
  Color get primaryHover => _palette.primary.hover;

  /// Opaque primary pressed fill.
  Color get primaryPressed => _palette.primary.pressed;

  /// Soft primary selection background.
  Color get primarySubtle => _palette.subtle;

  /// Ink on a soft primary selection.
  Color get primarySubtleForeground => _palette.subtleInk;

  /// Emphasis on neutral surfaces.
  Color get primaryText => _palette.text;

  /// Solid destructive action colors.
  ControlColors get danger => _palette.danger;
}
