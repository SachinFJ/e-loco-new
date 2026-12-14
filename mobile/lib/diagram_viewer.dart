import 'package:flutter/material.dart';

import 'design.dart';
import 'tsd.dart';

class DiagramViewer extends StatefulWidget {
  const DiagramViewer({super.key, required this.locale, required this.image});

  final String locale;
  final Widget image;

  @override
  State<DiagramViewer> createState() => _DiagramViewerState();
}

class _DiagramViewerState extends State<DiagramViewer>
    with SingleTickerProviderStateMixin {
  static const _maxScale = 8.0;
  static const _step = 1.5;
  static const _epsilon = 0.001;

  final _transform = TransformationController();
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_applyAnimation);
  late Matrix4Tween _tween;
  var _targetScale = 1.0;
  var _viewport = Size.zero;

  double get _scale => _transform.value.getMaxScaleOnAxis();
  double get _requestedScale => _animation.isAnimating ? _targetScale : _scale;

  void _applyAnimation() {
    _transform.value = _tween.transform(
      Curves.easeOutCubic.transform(_animation.value),
    );
  }

  String _label(String en, String hi) => localized(widget.locale, en, hi);

  void _zoomTo(double requested, {Offset? focalPoint}) {
    final scale = requested.clamp(1.0, _maxScale);
    final anchor = focalPoint ?? _viewport.center(Offset.zero);
    final scenePoint = _transform.toScene(anchor);
    final translation = anchor - scenePoint * scale;
    final target = Matrix4.diagonal3Values(scale, scale, scale)
      ..setTranslationRaw(
        translation.dx.clamp(_viewport.width * (1 - scale), 0.0),
        translation.dy.clamp(_viewport.height * (1 - scale), 0.0),
        0,
      );
    _targetScale = scale;
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
      _transform.value = target;
      return;
    }
    _tween = Matrix4Tween(begin: _transform.value.clone(), end: target);
    _animation.forward(from: 0);
  }

  @override
  void dispose() {
    _animation.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: headerInk,
    appBar: handbookAppBar(title: Text(_label('Diagram', 'आरेख'))),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                _viewport = constraints.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTapDown: (details) =>
                      _doubleTapPoint = details.localPosition,
                  onDoubleTap: () => _zoomTo(
                    _requestedScale > 1 + _epsilon ? 1 : 2,
                    focalPoint: _doubleTapPoint,
                  ),
                  child: InteractiveViewer(
                    transformationController: _transform,
                    minScale: 1,
                    maxScale: _maxScale,
                    onInteractionStart: (_) => _animation.stop(),
                    child: SizedBox.expand(child: Center(child: widget.image)),
                  ),
                );
              },
            ),
          ),

          DecoratedBox(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Column(
                children: [
                  Text(
                    _label(
                      'Pinch or double-tap to zoom',
                      'ज़ूम के लिए पिंच या दो बार टैप करें',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  ValueListenableBuilder<Matrix4>(
                    valueListenable: _transform,
                    builder: (context, matrix, _) {
                      final scale = matrix.getMaxScaleOnAxis();
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filledTonal(
                            icon: const Icon(Icons.remove_rounded),
                            tooltip: _label('Zoom out', 'ज़ूम घटाएँ'),
                            onPressed: scale > 1 + _epsilon
                                ? () => _zoomTo(_requestedScale / _step)
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${(scale * 100).round()}%',
                            style: sectionStyle,
                          ),
                          const SizedBox(width: 12),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.add_rounded),
                            tooltip: _label('Zoom in', 'ज़ूम बढ़ाएँ'),
                            onPressed: scale < _maxScale - _epsilon
                                ? () => _zoomTo(_requestedScale * _step)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.fit_screen_rounded),
                            tooltip: _label(
                              'Fit to screen',
                              'स्क्रीन में फ़िट करें',
                            ),
                            onPressed: scale > 1 + _epsilon
                                ? () => _zoomTo(1)
                                : null,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Offset? _doubleTapPoint;
}
