import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design.dart';

const readerFont = 'ReaderInter';
const readerFallback = ['ReaderDevanagari'];
const readerBodySize = 15.5;
const readerBodyHeight = 1.5;
const readerBodyColor = Color(0xFF26333A);
const readerInset = EdgeInsets.fromLTRB(18, 18, 18, 30);

const readerBodyText = TextStyle(
  color: readerBodyColor,
  fontFamily: readerFont,
  fontFamilyFallback: readerFallback,
  fontSize: readerBodySize,
  height: readerBodyHeight,
  letterSpacing: 0,
);

PreferredSizeWidget contentAppBar({
  required String title,
  List<Widget> actions = const [],
}) => AppBar(
  title: Text(
    title,
    style: readerBodyText.copyWith(
      color: headerInk,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  ),
  backgroundColor: Colors.white,
  foregroundColor: headerInk,
  systemOverlayStyle: lightSystemUi,
  actions: actions,
  bottom: const PreferredSize(
    preferredSize: Size.fromHeight(1),
    child: Divider(height: 1, thickness: 1),
  ),
);

class ContentHeading extends StatelessWidget {
  const ContentHeading({
    super.key,
    required this.title,
    required this.contextLabel,
    this.badge,
  });
  final String title, contextLabel;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Text(
            contextLabel,
            style: readerBodyText.copyWith(
              color: linkInk,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (badge != null) badge!,
        ],
      ),
      const SizedBox(height: 8),
      Semantics(
        header: true,
        child: Text(
          title,
          style: readerBodyText.copyWith(
            color: headerInk,
            fontSize: 20.5,
            fontWeight: FontWeight.w700,
            height: 1.26,
          ),
        ),
      ),
      const SizedBox(height: 10),
      const SizedBox(width: 44, height: 3, child: ColoredBox(color: amber)),
    ],
  );
}

class ContentCallout extends StatelessWidget {
  const ContentCallout({
    super.key,
    required this.icon,
    required this.text,
    this.label,
    this.textSize = 13,
  });
  final IconData icon;
  final String text;
  final String? label;
  final double textSize;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: statusPaper,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: linkInk, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label != null)
                Text(
                  label!,
                  style: readerBodyText.copyWith(
                    color: linkInk,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (text.isNotEmpty)
                Text(text, style: readerBodyText.copyWith(fontSize: textSize)),
            ],
          ),
        ),
      ],
    ),
  );
}

class ContentTable extends StatelessWidget {
  const ContentTable({
    super.key,
    required this.minimumWidth,
    required this.scrollHint,
    required this.builder,
  });
  final double minimumWidth;
  final String scrollHint;
  final Widget Function(double width) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final available = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width - readerInset.horizontal;
      final width = math.max(available, minimumWidth);
      final table = SizedBox(width: width, child: builder(width));
      final scrolls = width > available + 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (scrolls)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                scrollHint,
                style: readerBodyText.copyWith(fontSize: 12, color: linkInk),
              ),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: scrolls
                ? Scrollbar(
                    notificationPredicate: (notice) =>
                        notice.metrics.axis == Axis.horizontal,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: table,
                    ),
                  )
                : table,
          ),
        ],
      );
    },
  );
}
