import 'package:flutter/material.dart';

/// App-wide theme: rounded filled inputs, consistent cards and buttons.
ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.deepPurple);
  final radius = BorderRadius.circular(12);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: .4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
      collapsedShape: RoundedRectangleBorder(borderRadius: radius),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
  );
}

/// Header for a form section: primary-colored title with an accent bar.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.level = 1});
  final String text;
  final int level; // 1 = section, 2 = sub-section

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = text.replaceAll('_', ' ');
    if (level > 1) {
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Text(
          label.toUpperCase(),
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _capitalize(label),
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card that groups the fields of one section.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [SectionHeader(title), ...children],
          ),
        ),
      ),
    );
  }
}

/// Vertical gap between fields.
const fieldGap = SizedBox(height: 12);

/// Centered, width-limited scrollable page body for forms.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.children, this.maxWidth = 720});
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

String _capitalize(String s) {
  if (s.isEmpty) return s;
  final first = s[0] == 'i' ? 'İ' : s[0].toUpperCase();
  return first + s.substring(1);
}

/// Turkish-aware upper case ("işlem" -> "İŞLEM").
String trUpper(String s) => s.replaceAll('i', 'İ').toUpperCase();

/// Turkish-aware capitalization of a schema label ("ilçe" -> "İlçe").
String capitalizeTr(String s) => _capitalize(s.replaceAll('_', ' '));

/// Turkish-aware title case ("HACI ALİ BEY Mah." -> "Hacı Ali Bey Mah.").
/// Used for proper nouns like il / ilçe / mahalle so dropdowns don't SHOUT.
String titleCaseTr(String s) {
  if (s.isEmpty) return s;
  final lower = s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  return lower.split(RegExp(r'(\s+)')).map((w) {
    if (w.isEmpty || w.trim().isEmpty) return w;
    final first = w[0] == 'i' ? 'İ' : w[0].toUpperCase();
    return first + w.substring(1);
  }).join();
}
