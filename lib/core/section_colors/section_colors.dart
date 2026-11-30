import 'package:material_ui/material_ui.dart';

/// The colours the user picked for the plain sections (cards, history months,
/// pantry categories): everything that is neither printed on paper nor an
/// e-ink shelf label. Also the background of the whole app
/// ([appBackground]). `null` keeps the theme's colour.
@immutable
final class SectionColors {
  const new({this.background, this.text, this.appBackground});

  static const none = SectionColors();

  /// The look the app ships with: what a device without saved colours
  /// (or after a reset) shows. Fields left null follow the theme.
  static const defaults = SectionColors(
    background: Color(0xFFF0F0F0),
    appBackground: Color(0xFFFFF1E3),
  );

  final Color? background;
  final Color? text;

  /// Behind every screen (and the app bar); the theme turns light or dark
  /// to match it.
  final Color? appBackground;

  /// No section colour chosen (the app background doesn't count).
  bool get sectionsDefault => background == null && text == null;

  SectionColors withBackground(Color? value) => SectionColors(
    background: value,
    text: text,
    appBackground: appBackground,
  );

  SectionColors withText(Color? value) => SectionColors(
    background: background,
    text: value,
    appBackground: appBackground,
  );

  SectionColors withAppBackground(Color? value) =>
      SectionColors(background: background, text: text, appBackground: value);

  @override
  bool operator ==(Object other) =>
      other is SectionColors &&
      other.background == background &&
      other.text == text &&
      other.appBackground == appBackground;

  @override
  int get hashCode => Object.hash(background, text, appBackground);

  /// Background swatches offered in Settings: light papers, then darks.
  static const backgrounds = [
    Color(0xFFFFFFFF),
    Color(0xFFFFF8E1),
    Color(0xFFE8F5E9),
    Color(0xFFE3F2FD),
    Color(0xFFF3E5F5),
    Color(0xFFFCE4EC),
    Color(0xFFECEFF1),
    Color(0xFF263238),
    Color(0xFF1A237E),
    Color(0xFF1B5E20),
    Color(0xFF000000),
  ];

  /// Text swatches: inks for light backgrounds, then for dark ones
  /// (phosphor green and amber suit the terminal font).
  static const texts = [
    Color(0xFF000000),
    Color(0xFF424242),
    Color(0xFF1B5E20),
    Color(0xFF0D47A1),
    Color(0xFFB71C1C),
    Color(0xFF4E342E),
    Color(0xFFFFFFFF),
    Color(0xFF39FF14),
    Color(0xFFFFB000),
  ];
}
