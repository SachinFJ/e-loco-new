import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'state.dart';

const appName = 'Electric Loco TSD';
const ink = Color(0xff132344);
const headerInk = Color(0xff102349);
const splashInk = headerInk;
const paper = Color(0xfff4f7fc);
const outline = Color(0xff5b6b86);
const hairline = Color(0xffdfe6f1);
const statusPaper = Color(0xffebf1ff);
const linkInk = Color(0xff2452da);
const mint = Color(0xff047764);
const violet = Color(0xff7245c5);
const coral = Color(0xffb94a21);
const successBg = Color(0xffdef7ee);
const danger = Color(0xffb5283d);
const radius = BorderRadius.all(Radius.circular(16));
const shadow = [
  BoxShadow(color: Color(0x0919316b), blurRadius: 12, offset: Offset(0, 4)),
];
const panel = BoxDecoration(
  color: Colors.white,
  borderRadius: radius,
  boxShadow: shadow,
);
const lightSystemUi = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);
const darkSystemUi = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const _fieldBorder = OutlineInputBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
  borderSide: BorderSide(color: hairline),
);
const _shape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
);
const labelStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w600,
  height: 1.4,
  letterSpacing: 0,
);
const sectionStyle = TextStyle(
  fontSize: 18,
  color: ink,
  fontWeight: FontWeight.w700,
  height: 1.4,
  letterSpacing: -.35,
);
const smallStyle = TextStyle(
  color: outline,
  fontSize: 13,
  height: 1.45,
  fontWeight: FontWeight.w400,
  letterSpacing: 0,
);

final tsdTheme = ThemeData(
  useMaterial3: true,
  fontFamily: 'ReaderInter',
  fontFamilyFallback: const ['ReaderDevanagari'],
  scaffoldBackgroundColor: paper,
  colorScheme: ColorScheme.fromSeed(seedColor: linkInk, surface: Colors.white)
      .copyWith(
        primary: linkInk,
        onPrimary: Colors.white,
        onSurface: ink,
        onSurfaceVariant: outline,
        outline: outline,
        outlineVariant: hairline,
        primaryContainer: statusPaper,
        secondaryContainer: statusPaper,
        onSecondaryContainer: linkInk,
        error: danger,
      ),
  dividerTheme: const DividerThemeData(color: hairline, thickness: 1),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    foregroundColor: ink,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    systemOverlayStyle: lightSystemUi,
    toolbarHeight: 62,
    titleSpacing: 4,
    titleTextStyle: TextStyle(
      fontFamily: 'ReaderInter',
      fontFamilyFallback: ['ReaderDevanagari'],
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: ink,
      letterSpacing: -.25,
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    hintStyle: smallStyle.copyWith(fontSize: 14),
    labelStyle: labelStyle.copyWith(color: outline),
    prefixIconColor: linkInk,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: _fieldBorder,
    enabledBorder: _fieldBorder,
    focusedBorder: _fieldBorder.copyWith(
      borderSide: const BorderSide(color: linkInk, width: 1.6),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: linkInk,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 52),
      shape: _shape,
      textStyle: labelStyle,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: linkInk,
      minimumSize: const Size(0, 48),
      shape: _shape,
      side: const BorderSide(color: hairline),
      textStyle: labelStyle,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(textStyle: labelStyle, shape: _shape),
  ),
  listTileTheme: const ListTileThemeData(
    titleTextStyle: TextStyle(
      fontFamily: 'ReaderInter',
      fontFamilyFallback: ['ReaderDevanagari'],
      fontWeight: FontWeight.w600,
      fontSize: 15,
      color: ink,
      height: 1.45,
    ),
    subtitleTextStyle: smallStyle,
    iconColor: outline,
    horizontalTitleGap: 12,
  ),
  expansionTileTheme: const ExpansionTileThemeData(
    backgroundColor: Colors.white,
    collapsedBackgroundColor: Colors.white,
    shape: _shape,
    collapsedShape: _shape,
    iconColor: linkInk,
    textColor: linkInk,
  ),
  progressIndicatorTheme: const ProgressIndicatorThemeData(
    color: linkInk,
    linearTrackColor: hairline,
    linearMinHeight: 5,
    borderRadius: radius,
  ),
  navigationBarTheme: NavigationBarThemeData(
    height: 68,
    backgroundColor: Colors.white,
    elevation: 0,
    indicatorColor: statusPaper,
    labelTextStyle: WidgetStateProperty.resolveWith(
      (s) => smallStyle.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: s.contains(WidgetState.selected) ? linkInk : outline,
      ),
    ),
  ),
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _EnterPage(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    },
  ),
);

class _EnterPage extends PageTransitionsBuilder {
  const _EnterPage();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.045, 0),
          end: Offset.zero,
        ).animate(eased),
        child: child,
      ),
    );
  }
}

AppBar handbookAppBar({Widget? title, List<Widget> actions = const []}) =>
    AppBar(
      title: title,
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1),
      ),
    );

class ReaderBody extends StatelessWidget {
  const ReaderBody({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: child,
      ),
    ),
  );
}

class RailEmblem extends StatelessWidget {
  const RailEmblem({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/mark.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class RailHeader extends StatelessWidget {
  const RailHeader({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: headerInk,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 14, 0),
          child: Row(
            children: [
              const RailEmblem(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  appName,
                  style: sectionStyle.copyWith(color: Colors.white),
                ),
              ),
              LanguageSwitch(state: state, dark: true),
            ],
          ),
        ),
        AspectRatio(
          aspectRatio: 2.5,
          child: Image.asset(
            'assets/sunrise.png',
            width: double.infinity,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ],
    ),
  );
}

class RailLoader extends StatefulWidget {
  const RailLoader({super.key, this.color = linkInk, this.size = 24});
  final Color color;
  final double size;
  @override
  State<RailLoader> createState() => _RailLoaderState();
}

class _RailLoaderState extends State<RailLoader>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return Semantics(
      label: Localizations.localeOf(context).languageCode == 'hi'
          ? 'लोड हो रहा है'
          : 'Loading',
      liveRegion: true,
      child: SizedBox(
        width: size * 1.25,
        height: size,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, _) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-.25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (int i = 0; i < 3; i++)
                  Container(
                    width: size * .2,
                    height:
                        size *
                        (_motion.isAnimating
                            ? 0.6 +
                                  .25 *
                                      math.cos(
                                        2 * math.pi * (_motion.value - i / 4),
                                      )
                            : .7),
                    decoration: BoxDecoration(
                      color: widget.color,
                      borderRadius: radius,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IconBlock extends StatelessWidget {
  const IconBlock(this.icon, {super.key, this.tone = linkInk, this.size = 42});
  final IconData icon;
  final Color tone;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tone.withAlpha(24),
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(icon, size: size * .53, color: tone),
  );
}

class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
    required this.title,
    required this.leading,
    required this.onTap,
    this.detail,
    this.accent = false,
  });
  final Widget leading;
  final String title;
  final String? detail;
  final bool accent;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: panel,
    child: Material(
      color: accent ? statusPaper : Colors.white,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: labelStyle.copyWith(color: ink)),
                    if (detail != null) ...[
                      const SizedBox(height: 3),
                      Text(detail!, style: smallStyle),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right_rounded, size: 21, color: outline),
            ],
          ),
        ),
      ),
    ),
  );
}

class FaultCode extends StatelessWidget {
  const FaultCode(this.code, {super.key, this.stamp = false});
  final String code;
  final bool stamp;
  @override
  Widget build(BuildContext context) => Container(
    padding: stamp
        ? const EdgeInsets.symmetric(horizontal: 9, vertical: 4)
        : EdgeInsets.zero,
    decoration: BoxDecoration(
      color: stamp ? statusPaper : null,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      code,
      style: const TextStyle(
        color: linkInk,
        fontFamily: 'monospace',
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key, required this.state, this.dark = false});
  final AppState state;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : linkInk;
    return PopupMenuButton<String>(
      tooltip: state.label('Language', 'भाषा'),
      color: Colors.white,
      shape: _shape,
      position: PopupMenuPosition.under,
      onSelected: state.changeLocale,
      initialValue: state.locale,
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'en', child: Text('English')),
        PopupMenuItem(value: 'hi', child: Text('हिंदी')),
      ],
      child: SizedBox(
        height: 48,
        child: Center(
          child: Container(
            decoration: BoxDecoration(
              color: dark ? Colors.white.withAlpha(30) : statusPaper,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.translate_rounded, size: 17, color: fg),
                const SizedBox(width: 6),
                Text(
                  state.label('EN', 'हिंदी'),
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
