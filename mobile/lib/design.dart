import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state.dart';

const ink = Color(0xFF161E22);
const appName = 'Electric Loco TSD';
const headerInk = Color(0xFF152730);
const splashInk = Color(0xFF152730);
const paper = Color(0xFFF7F5EF);
const amber = Color(0xFFEDAC49);
const paleAmber = Color(0xFFF5D088);
const outline = Color(0xFF758077);
const hairline = Color(0xFFC8CDC1);
const statusPaper = Color(0xFFE3EEE8);
const linkInk = Color(0xFF234A45);

const lightSystemUi = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: paper,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const darkSystemUi = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: paper,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const _fieldBorder = OutlineInputBorder(
  borderRadius: BorderRadius.all(Radius.circular(8)),
  borderSide: BorderSide(color: outline),
);

final tsdTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: paper,
  colorScheme: ColorScheme.fromSeed(seedColor: amber, surface: paper).copyWith(
    primary: linkInk,
    onSurface: ink,
    onSurfaceVariant: ink,
    outline: outline,
    outlineVariant: hairline,
  ),
  dividerTheme: const DividerThemeData(color: hairline, thickness: 1),
  bottomSheetTheme: const BottomSheetThemeData(
    surfaceTintColor: Colors.transparent,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: paper,
    foregroundColor: ink,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    systemOverlayStyle: lightSystemUi,
    titleTextStyle: TextStyle(
      color: ink,
      fontSize: 19,
      fontWeight: FontWeight.w700,
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    filled: true,
    fillColor: paper,
    border: _fieldBorder,
    enabledBorder: _fieldBorder,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: linkInk, width: 1.5),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: amber,
      foregroundColor: ink,
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
  ),
);

AppBar handbookAppBar({Widget? title, List<Widget> actions = const []}) =>
    AppBar(
      title: title,
      backgroundColor: headerInk,
      foregroundColor: Colors.white,
      systemOverlayStyle: darkSystemUi,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      actions: actions,
    );

class ReaderBody extends StatelessWidget {
  const ReaderBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: child,
      ),
    ),
  );
}

class RailEmblem extends StatelessWidget {
  const RailEmblem({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _RailEmblemPainter()),
  );
}

class _RailEmblemPainter extends CustomPainter {
  const _RailEmblemPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final stroke = Paint()
      ..color = amber
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(15, 5)
        ..lineTo(18, 2)
        ..lineTo(30, 2)
        ..lineTo(33, 5)
        ..moveTo(19, 3)
        ..lineTo(24, 10)
        ..lineTo(29, 3)
        ..moveTo(8, 46)
        ..lineTo(15, 39)
        ..lineTo(33, 39)
        ..lineTo(40, 46)
        ..moveTo(10, 44)
        ..lineTo(38, 44),
      stroke,
    );
    final train = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(7, 10, 41, 37),
          const Radius.circular(8),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(12, 15, 22, 24),
          const Radius.circular(2),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(26, 15, 36, 24),
          const Radius.circular(2),
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(15, 30), radius: 2.6))
      ..addOval(Rect.fromCircle(center: const Offset(33, 30), radius: 2.6))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(train, Paint()..color = amber);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RailEmblemPainter oldDelegate) => false;
}

class CatenaryStrip extends StatelessWidget {
  const CatenaryStrip({super.key, this.height = 46, this.dark = false});
  final double height;
  final bool dark;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(painter: _CatenaryPainter(dark)),
    ),
  );
}

class _CatenaryPainter extends CustomPainter {
  const _CatenaryPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wire = Paint()
      ..color = dark ? hairline.withAlpha(125) : outline.withAlpha(145)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final pole = Paint()
      ..color = dark ? hairline.withAlpha(160) : outline
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(0, h - 1), Offset(w, h - 1), pole);
    for (final x in [0.47, 0.68, 0.92]) {
      final top = h * (1.18 - x);
      canvas.drawLine(Offset(w * x, h), Offset(w * x, top), pole);
      canvas.drawLine(
        Offset(w * x, top + 6),
        Offset(w * (x + 0.055), top),
        wire,
      );
    }
    for (final y in [0.07, 0.17, 0.27]) {
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.22, h)
          ..quadraticBezierTo(w * 0.58, h * 0.56, w, h * y),
        wire,
      );
    }
  }

  @override
  bool shouldRepaint(_CatenaryPainter oldDelegate) => dark != oldDelegate.dark;
}

class FaultCode extends StatelessWidget {
  const FaultCode(this.code, {super.key, this.stamp = false});
  final String code;
  final bool stamp;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      code,
      style: const TextStyle(
        color: ink,
        fontFamily: 'monospace',
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
    if (!stamp) return label;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: paleAmber,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: label,
      ),
    );
  }
}

class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key, required this.state, this.dark = false});
  final AppState state;
  final bool dark;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: state.label('Language', 'भाषा'),
    color: paper,
    surfaceTintColor: Colors.transparent,
    onSelected: state.changeLocale,
    initialValue: state.locale,
    itemBuilder: (context) => const [
      PopupMenuItem(value: 'en', child: Text('English')),
      PopupMenuItem(value: 'hi', child: Text('हिंदी')),
    ],
    child: SizedBox(
      height: 48,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? headerInk : paper,
            border: dark ? null : Border.all(color: outline),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.label('English', 'हिंदी'),
                  style: TextStyle(
                    color: dark ? paper : ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: dark ? paper : ink,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
