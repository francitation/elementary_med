import 'package:flutter/material.dart';

import 'flow_design.dart';

export 'flow_design.dart';

// Alias históricos de la paleta. Apuntan al sistema de FlowColors para que las
// pantallas antiguas hereden la identidad nueva. El color funcional (acierto,
// error, tiempo) siempre va con icono y texto, nunca como señal aislada.
const navy = FlowColors.navy;
const frenchBlue = FlowColors.ice;
const sun = FlowColors.amber;

const nightCanvas = FlowColors.abyss;
const nightSurface = FlowColors.deep;
const nightElevated = FlowColors.raised;
const nightInset = Color(0xFF1A2C52);
const nightBorder = FlowColors.line;
const nightBorderStrong = FlowColors.lineStrong;
const flowBlue = FlowColors.blueBright;
const flowHeroLight = FlowColors.navy;
const flowHistorySurface = Color(0xFF2B1F36);
// El cian dejó de ser acento: estos nombres se conservan como alias del azul.
const accentCyan = FlowColors.blue;
const accentViolet = FlowColors.blueBright;
const nightText = FlowColors.white;
const nightMuted = FlowColors.mist;
const successBright = FlowColors.success;
const errorCoral = FlowColors.danger;
const warningAmber = FlowColors.timeOrange;

/// Tiempo restante con escala funcional verde → amarillo → naranja → rojo,
/// independiente del color de la ruta.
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

  @override
  Widget build(BuildContext context) {
    final fraction = total <= 0 ? 0.0 : (remaining / total).clamp(0.0, 1.0);
    final color = FlowColors.time(fraction);
    return Semantics(
      label: label,
      value: '${(fraction * 100).round()} %',
      child: SizedBox(
        height: 6,
        child: CustomPaint(painter: _TimePainter(fraction, color)),
      ),
    );
  }
}

class _TimePainter extends CustomPainter {
  const _TimePainter(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = const Color(0xFF0C1A38),
    );
    if (fraction <= 0) return;
    final fill = Rect.fromLTWH(0, 0, size.width * fraction, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fill.inflate(2), r * 2),
      Paint()..color = color.withValues(alpha: .18),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(fill, r), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TimePainter old) =>
      old.fraction != fraction || old.color != color;
}

/// Transición de profundidad compartida. La pantalla entrante llega desde
/// un plano apenas más atrás (escala 0,94 → 1, sube 2 %) y se aclara sobre
/// su propio fondo de luz; la saliente avanza levemente hacia la persona y
/// se oscurece, como si se atravesara. Al volver, el movimiento se invierte.
/// Solo capas de transformación y opacidad: sin recortes ni saveLayer.
Widget flowTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (FlowMotion.reduced(context)) return FlowBackdrop(child: child);
  final enter = CurvedAnimation(
    parent: animation,
    curve: FlowMotion.enter,
    reverseCurve: const Cubic(.4, 0, .9, .4),
  );
  final behind = CurvedAnimation(
    parent: secondaryAnimation,
    curve: FlowMotion.enter,
    reverseCurve: FlowMotion.enter.flipped,
  );
  return ScaleTransition(
    scale: Tween(begin: 1.0, end: 1.035).animate(behind),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(.05, .7, curve: Curves.easeOut),
            reverseCurve: const Interval(.2, 1, curve: Curves.easeIn),
          ),
          child: ScaleTransition(
            scale: Tween(begin: .94, end: 1.0).animate(enter),
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, .02),
                end: Offset.zero,
              ).animate(enter),
              child: FlowBackdrop(child: child),
            ),
          ),
        ),
        IgnorePointer(
          child: FadeTransition(
            opacity: Tween(begin: 0.0, end: .6).animate(behind),
            child: const ColoredBox(color: Colors.black),
          ),
        ),
      ],
    ),
  );
}

class FlowPageTransitionsBuilder extends PageTransitionsBuilder {
  const FlowPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 480);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 360);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => flowTransition(context, animation, secondaryAnimation, child);
}

Route<void> flowRoute(BuildContext context, WidgetBuilder builder) {
  final reduceMotion = FlowMotion.reduced(context);
  return PageRouteBuilder<void>(
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 480),
    reverseTransitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 360),
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: flowTransition,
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
    fontSize: 27,
    fontWeight: FontWeight.w800,
    letterSpacing: -.7,
    height: 1.2,
    color: nightText,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const compactQuestion = TextStyle(
    fontSize: 23,
    fontWeight: FontWeight.w800,
    letterSpacing: -.5,
    height: 1.22,
    color: nightText,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const context = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: nightMuted,
  );
  static const answer = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: nightText,
  );
  static const explanation = TextStyle(
    fontSize: 16,
    height: 1.45,
    color: nightText,
  );
}

/// Superficie de lectura para casos clínicos y teoría: material elevado con
/// una luz suave en la esquina, sin competir con el texto.
class FlowReadingSurface extends StatelessWidget {
  const FlowReadingSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FlowSurface(
    glow: FlowColors.blue,
    padding: const EdgeInsets.all(AppSpace.lg),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Tema único de aplicación. Se conserva el nombre para no alterar las rutas
/// antiguas que todavía lo solicitan explícitamente.
ThemeData appTheme() => navigationTheme();

Color _accentPartner(Color accent) => switch (accent) {
  FlowColors.blue || FlowColors.blueBright => const Color(0xFF8C7BFF),
  FlowColors.lilac => const Color(0xFFE0B4FF),
  FlowColors.peach => FlowColors.salmon,
  FlowColors.amber => FlowColors.peach,
  _ => Color.lerp(accent, FlowColors.lilac, .4)!,
};

OutlinedBorder _shape(double r) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

/// Tema compartido para las pantallas y componentes de toda la aplicación.
ThemeData navigationTheme({Color accent = FlowColors.blue}) => ThemeData(
  fontFamily: 'Elemental',
  useMaterial3: true,
  brightness: Brightness.dark,
  // Las rutas pintan FlowBackdrop debajo de cada pantalla.
  scaffoldBackgroundColor: Colors.transparent,
  canvasColor: FlowColors.deep,
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FlowPageTransitionsBuilder(),
      TargetPlatform.iOS: FlowPageTransitionsBuilder(),
      TargetPlatform.windows: FlowPageTransitionsBuilder(),
      TargetPlatform.linux: FlowPageTransitionsBuilder(),
      TargetPlatform.macOS: FlowPageTransitionsBuilder(),
    },
  ),
  colorScheme:
      ColorScheme.fromSeed(
        seedColor: FlowColors.blue,
        brightness: Brightness.dark,
        surface: FlowColors.deep,
      ).copyWith(
        primary: accent,
        onPrimary: FlowColors.abyss,
        primaryContainer: FlowColors.navy,
        onPrimaryContainer: FlowColors.white,
        secondary: FlowColors.ice,
        onSecondary: FlowColors.abyss,
        secondaryContainer: const Color(0xFF173469),
        onSecondaryContainer: FlowColors.white,
        tertiary: FlowColors.amber,
        onTertiary: FlowColors.abyss,
        error: FlowColors.danger,
        onError: FlowColors.abyss,
        surface: FlowColors.deep,
        onSurface: FlowColors.white,
        onSurfaceVariant: FlowColors.mist,
        surfaceContainerLowest: FlowColors.abyss,
        surfaceContainerLow: const Color(0xFF081430),
        surfaceContainer: FlowColors.deep,
        surfaceContainerHigh: FlowColors.raised,
        surfaceContainerHighest: const Color(0xFF1A2E58),
        outline: FlowColors.lineStrong,
        outlineVariant: FlowColors.line,
      ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    foregroundColor: FlowColors.white,
    centerTitle: false,
    elevation: 0,
    scrolledUnderElevation: 0,
    titleTextStyle: TextStyle(
      fontFamily: 'Elemental',
      fontSize: 20,
      fontWeight: FontWeight.w900,
      letterSpacing: -.4,
      color: FlowColors.white,
    ),
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: FlowColors.deep,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: FlowColors.line),
      borderRadius: BorderRadius.circular(FlowRadius.surface),
    ),
  ),
  textTheme: const TextTheme(
    displaySmall: FlowType.display,
    headlineLarge: TextStyle(
      fontSize: 32,
      fontWeight: FontWeight.w900,
      letterSpacing: -1,
      color: FlowColors.white,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w900,
      letterSpacing: -.8,
      color: FlowColors.white,
    ),
    headlineSmall: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      letterSpacing: -.5,
      color: FlowColors.white,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      letterSpacing: -.3,
      color: FlowColors.white,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      letterSpacing: -.2,
      color: FlowColors.white,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: FlowColors.white,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: FlowColors.white),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: FlowColors.mist),
    bodySmall: TextStyle(fontSize: 12, height: 1.4, color: FlowColors.mist),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: .8,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      // Two-tone fill: the accent leans into its neighbour on the ribbon.
      backgroundBuilder: (context, states, child) {
        if (states.contains(WidgetState.disabled)) return child!;
        final partner = _accentPartner(accent);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FlowRadius.control),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [accent, partner],
            ),
          ),
          child: child,
        );
      },
      backgroundColor: accent,
      foregroundColor: FlowColors.abyss,
      disabledBackgroundColor: FlowColors.raised,
      disabledForegroundColor: FlowColors.slate,
      minimumSize: const Size(48, 54),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shape: _shape(FlowRadius.control),
      textStyle: const TextStyle(
        fontFamily: 'Elemental',
        fontSize: 15,
        fontWeight: FontWeight.w800,
        letterSpacing: -.1,
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: FlowColors.white,
      backgroundColor: FlowColors.deep.withValues(alpha: .6),
      side: const BorderSide(color: FlowColors.lineStrong),
      minimumSize: const Size(48, 54),
      shape: _shape(FlowRadius.control),
      textStyle: const TextStyle(
        fontFamily: 'Elemental',
        fontWeight: FontWeight.w700,
      ),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: FlowColors.ice,
      minimumSize: const Size(48, 48),
      shape: _shape(FlowRadius.chip),
      textStyle: const TextStyle(
        fontFamily: 'Elemental',
        fontWeight: FontWeight.w700,
      ),
    ),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: IconButton.styleFrom(foregroundColor: FlowColors.mist),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: const Color(0xFF081430),
    hintStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.slate,
    ),
    labelStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.mist,
    ),
    prefixIconColor: FlowColors.ice,
    suffixIconColor: FlowColors.mist,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FlowRadius.control),
      borderSide: const BorderSide(color: FlowColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FlowRadius.control),
      borderSide: const BorderSide(color: FlowColors.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FlowRadius.control),
      borderSide: BorderSide(color: accent, width: 1.6),
    ),
  ),
  tabBarTheme: TabBarThemeData(
    labelColor: FlowColors.white,
    unselectedLabelColor: FlowColors.slate,
    indicatorColor: accent,
    indicatorSize: TabBarIndicatorSize.label,
    dividerColor: FlowColors.line,
    labelStyle: const TextStyle(
      fontFamily: 'Elemental',
      fontWeight: FontWeight.w800,
      fontSize: 14,
    ),
    unselectedLabelStyle: const TextStyle(
      fontFamily: 'Elemental',
      fontWeight: FontWeight.w600,
      fontSize: 14,
    ),
  ),
  listTileTheme: ListTileThemeData(
    iconColor: FlowColors.ice,
    textColor: FlowColors.white,
    shape: _shape(FlowRadius.control),
  ),
  expansionTileTheme: const ExpansionTileThemeData(
    iconColor: FlowColors.ice,
    collapsedIconColor: FlowColors.mist,
    textColor: FlowColors.white,
    collapsedTextColor: FlowColors.white,
  ),
  iconTheme: const IconThemeData(color: FlowColors.mist),
  dividerTheme: const DividerThemeData(color: FlowColors.line, thickness: 1),
  progressIndicatorTheme: ProgressIndicatorThemeData(
    color: accent,
    linearTrackColor: const Color(0xFF0C1A38),
    circularTrackColor: const Color(0xFF0C1A38),
  ),
  checkboxTheme: CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return const Color(0xFF081430);
    }),
    checkColor: const WidgetStatePropertyAll(FlowColors.abyss),
    side: const BorderSide(color: FlowColors.slate, width: 1.4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
  ),
  radioTheme: RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return FlowColors.slate;
    }),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return FlowColors.white;
      return FlowColors.slate;
    }),
    trackColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return accent;
      return const Color(0xFF081430);
    }),
    trackOutlineColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return Colors.transparent;
      return FlowColors.lineStrong;
    }),
  ),
  sliderTheme: SliderThemeData(
    activeTrackColor: accent,
    inactiveTrackColor: const Color(0xFF0C1A38),
    thumbColor: FlowColors.white,
    overlayColor: accent.withValues(alpha: .14),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: SegmentedButton.styleFrom(
      backgroundColor: const Color(0xFF081430),
      foregroundColor: FlowColors.mist,
      selectedBackgroundColor: const Color(0xFF173469),
      selectedForegroundColor: FlowColors.white,
      side: const BorderSide(color: FlowColors.line),
    ),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: FlowColors.deep,
    indicatorColor: Color(0xFF173469),
    iconTheme: WidgetStatePropertyAll(IconThemeData(color: FlowColors.mist)),
    labelTextStyle: WidgetStatePropertyAll(
      TextStyle(
        fontFamily: 'Elemental',
        color: FlowColors.white,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: const Color(0xFF081430),
    selectedColor: Color.lerp(FlowColors.deep, accent, .24),
    side: WidgetStateBorderSide.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.selected)
            ? accent.withValues(alpha: .55)
            : FlowColors.line,
      ),
    ),
    shape: _shape(FlowRadius.chip),
    labelStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.white,
      fontWeight: FontWeight.w600,
    ),
    checkmarkColor: accent,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: FlowColors.raised,
    surfaceTintColor: Colors.transparent,
    // Same material as the cards: a lit rim and a deep, blue-black shadow.
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FlowRadius.surface),
      side: const BorderSide(color: FlowColors.lineStrong),
    ),
    elevation: 24,
    shadowColor: const Color(0xFF01040D),
    barrierColor: const Color(0xB8020611),
    iconColor: FlowColors.lilac,
    actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
    titleTextStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.white,
      fontSize: 21,
      fontWeight: FontWeight.w800,
      letterSpacing: -.3,
    ),
    contentTextStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.mist,
      fontSize: 15,
      height: 1.45,
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: FlowColors.deep,
    modalBackgroundColor: FlowColors.deep,
    surfaceTintColor: Colors.transparent,
    showDragHandle: true,
    dragHandleColor: FlowColors.lineStrong,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(FlowRadius.hero),
      ),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: FlowColors.raised,
    contentTextStyle: const TextStyle(
      color: FlowColors.white,
      fontFamily: 'Elemental',
    ),
    actionTextColor: FlowColors.ice,
    behavior: SnackBarBehavior.floating,
    elevation: 12,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FlowRadius.control),
      side: const BorderSide(color: FlowColors.lineStrong),
    ),
  ),
  tooltipTheme: TooltipThemeData(
    decoration: BoxDecoration(
      color: FlowColors.raised,
      borderRadius: BorderRadius.circular(FlowRadius.chip),
      border: Border.all(color: FlowColors.line),
    ),
    textStyle: const TextStyle(
      fontFamily: 'Elemental',
      color: FlowColors.white,
      fontSize: 12,
    ),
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
  Widget build(BuildContext context) => FlowSurface(
    tint: color == null || color == nightSurface || color == nightElevated
        ? null
        : color,
    padding: padding,
    child: Material(type: MaterialType.transparency, child: child),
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
  Widget build(BuildContext context) =>
      FlowChip(text, color: color ?? FlowColors.ice);
}

class Stat extends StatelessWidget {
  final String value, label;
  const Stat(this.value, this.label, {super.key});
  @override
  Widget build(BuildContext context) =>
      FlowFigure(value: value, label: label, size: 30);
}
