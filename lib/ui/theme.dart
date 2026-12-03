import 'package:flutter/material.dart';

// Paleta compartida de Elementary•med. Los tonos semánticos también se usan
// con texto e iconos, nunca como señal de color aislada.
const navy = Color(0xFF082A55);
const frenchBlue = Color(0xFF8EC9FF);
const sun = Color(0xFFFFD34E);

const nightCanvas = Color(0xFF050D1B);
const nightSurface = Color(0xFF0B1830);
const nightElevated = Color(0xFF15243B);
const nightInset = Color(0xFF24344D);
const nightBorder = Color(0xFF34445F);
const nightBorderStrong = Color(0xFF52627B);
const flowBlue = Color(0xFF83B8FF);
const flowHeroLight = Color(0xFF15376B);
const flowHistorySurface = Color(0xFF272235);
const accentCyan = Color(0xFF86C6ED);
const accentViolet = flowBlue;
const nightText = Color(0xFFF4F7FC);
const nightMuted = Color(0xFFB8C5D8);
const successBright = Color(0xFF75D7A8);
const errorCoral = Color(0xFFFF9D8E);
const warningAmber = Color(0xFFFFB078);

/// The clock uses semantic colors independently of the route accent.
class FlowTimeBar extends StatelessWidget {
  const FlowTimeBar({
    super.key,
    required this.remaining,
    required this.total,
    required this.label,
  });

  final int remaining;
  final int total;
  final String label;

  static const _stops = [errorCoral, warningAmber, sun, successBright];

  @override
  Widget build(BuildContext context) {
    final fraction = total <= 0 ? 0.0 : (remaining / total).clamp(0.0, 1.0);
    final position = fraction * (_stops.length - 1);
    final start = position.floor().clamp(0, _stops.length - 2);
    return LinearProgressIndicator(
      value: fraction,
      minHeight: 4,
      borderRadius: BorderRadius.circular(4),
      backgroundColor: nightInset,
      color: Color.lerp(_stops[start], _stops[start + 1], position - start),
      semanticsLabel: label,
    );
  }
}

Route<void> flowRoute(BuildContext context, WidgetBuilder builder) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    reverseTransitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180),
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (_, animation, _, child) => reduceMotion
        ? child
        : ColoredBox(
            color: nightCanvas,
            child: FadeTransition(
              opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
              child: SlideTransition(
                position: animation
                    .drive(CurveTween(curve: Curves.easeOutCubic))
                    .drive(
                      Tween(begin: const Offset(0, .025), end: Offset.zero),
                    ),
                child: child,
              ),
            ),
          ),
  );
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}

/// Shared reading styles for study prompts and feedback.
abstract final class AppType {
  static const clinicalCase = TextStyle(
    color: nightText,
    fontSize: 17,
    height: 1.65,
    fontWeight: FontWeight.w400,
  );
  static const question = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w400,
    letterSpacing: -.35,
    height: 1.28,
    color: nightText,
  );
  static const compactQuestion = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w400,
    letterSpacing: -.25,
    height: 1.3,
    color: nightText,
  );
  static const context = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: nightMuted,
  );
  static const answer = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: nightText,
  );
  static const explanation = TextStyle(
    fontSize: 16,
    height: 1.45,
    color: nightText,
  );
}

class FlowReadingSurface extends StatelessWidget {
  const FlowReadingSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF132541), nightSurface, nightSurface],
        stops: [0, .48, 1],
      ),
      border: Border.all(color: nightBorder),
      borderRadius: BorderRadius.circular(AppSpace.xl),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Padding(padding: const EdgeInsets.all(AppSpace.lg), child: child),
    ),
  );
}

/// Tema único de aplicación. Se conserva el nombre para no alterar las rutas
/// antiguas que todavía lo solicitan explícitamente.
ThemeData appTheme() => navigationTheme();

/// Tema compartido para las pantallas y componentes de toda la aplicación.
ThemeData navigationTheme({Color accent = accentCyan}) => ThemeData(
  fontFamily: 'Elemental',
  useMaterial3: true,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: nightCanvas,
  colorScheme:
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
        surface: nightSurface,
      ).copyWith(
        primary: accent,
        onPrimary: navy,
        secondary: accentViolet,
        onSecondary: nightText,
        tertiary: sun,
        onTertiary: navy,
        error: errorCoral,
        onError: navy,
        surface: nightSurface,
        onSurface: nightText,
        outline: nightBorder,
      ),
  appBarTheme: const AppBarTheme(
    backgroundColor: nightCanvas,
    foregroundColor: nightText,
    centerTitle: false,
    elevation: 0,
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: nightSurface,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: nightInset),
      borderRadius: BorderRadius.circular(24),
    ),
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 32,
      fontWeight: FontWeight.w800,
      color: nightText,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w800,
      color: nightText,
    ),
    headlineSmall: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      color: nightText,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w700,
      color: nightText,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: nightText,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: nightText,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: nightText),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: nightMuted),
    bodySmall: TextStyle(fontSize: 12, height: 1.4, color: nightMuted),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: nightCanvas,
      minimumSize: const Size(48, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: const TextStyle(
        fontFamily: 'Elemental',
        fontWeight: FontWeight.w700,
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: nightText,
      side: const BorderSide(color: nightBorderStrong),
      minimumSize: const Size(48, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: accent,
      minimumSize: const Size(48, 48),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: nightElevated,
    hintStyle: const TextStyle(color: nightMuted),
    labelStyle: const TextStyle(color: nightMuted),
    prefixIconColor: accent,
    suffixIconColor: nightMuted,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: nightBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: nightBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: accent, width: 2),
    ),
  ),
  tabBarTheme: TabBarThemeData(
    labelColor: accent,
    unselectedLabelColor: nightMuted,
    indicatorColor: accent,
    dividerColor: nightInset,
  ),
  listTileTheme: ListTileThemeData(iconColor: accent, textColor: nightText),
  iconTheme: const IconThemeData(color: nightMuted),
  dividerTheme: const DividerThemeData(color: nightInset, thickness: 1),
  progressIndicatorTheme: ProgressIndicatorThemeData(
    color: accent,
    linearTrackColor: Color(0xFF26364F),
    circularTrackColor: Color(0xFF26364F),
  ),
  checkboxTheme: CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return nightElevated;
    }),
    checkColor: const WidgetStatePropertyAll(navy),
    side: const BorderSide(color: Color(0xFF71819A)),
  ),
  radioTheme: RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return nightMuted;
    }),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return nightMuted;
    }),
    trackColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return accent.withValues(alpha: .25);
      }
      return nightElevated;
    }),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: nightSurface,
    indicatorColor: Color(0xFF183B58),
    iconTheme: WidgetStatePropertyAll(IconThemeData(color: nightMuted)),
    labelTextStyle: WidgetStatePropertyAll(
      TextStyle(color: nightText, fontWeight: FontWeight.w600),
    ),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: nightElevated,
    selectedColor: Color(0xFF183B58),
    side: BorderSide(color: nightBorder),
    labelStyle: TextStyle(color: nightText, fontWeight: FontWeight.w600),
    checkmarkColor: accent,
  ),
  dialogTheme: const DialogThemeData(
    backgroundColor: nightSurface,
    titleTextStyle: TextStyle(
      fontFamily: 'Elemental',
      color: nightText,
      fontSize: 21,
      fontWeight: FontWeight.w700,
    ),
    contentTextStyle: TextStyle(
      fontFamily: 'Elemental',
      color: nightMuted,
      fontSize: 16,
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: nightSurface,
    modalBackgroundColor: nightSurface,
    showDragHandle: true,
    dragHandleColor: nightBorderStrong,
  ),
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: nightElevated,
    contentTextStyle: TextStyle(color: nightText, fontFamily: 'Elemental'),
    behavior: SnackBarBehavior.floating,
  ),
);

class Panel extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  const Panel({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(AppSpace.xl),
  });
  @override
  Widget build(BuildContext context) => Card(
    color: color,
    child: Padding(padding: padding, child: child),
  );
}

class FlowMark extends StatelessWidget {
  final double size;
  const FlowMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Marca Elementary',
    image: true,
    child: Align(
      widthFactor: 1,
      heightFactor: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .22),
        child: ColoredBox(
          color: navy,
          child: Image.asset(
            'assets/branding/elementary_flow_mark.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    ),
  );
}

class Tag extends StatelessWidget {
  final String text;
  final Color? color;
  const Tag(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final tone = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: tone,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class Stat extends StatelessWidget {
  final String value, label;
  const Stat(this.value, this.label, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 135,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(label),
      ],
    ),
  );
}
