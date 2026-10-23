import 'package:flutter/gestures.dart';
import 'package:state_shell/material.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:google_fonts/google_fonts.dart';

class AppPreviewCanvas extends StatefulWidget {
  const AppPreviewCanvas({super.key, required this.preview});

  final Widget preview;

  @override
  State<AppPreviewCanvas> createState() => _AppPreviewCanvasState();
}

class _AppPreviewCanvasState extends State<AppPreviewCanvas> {
  static const _minZoom = 0.5;
  static const _maxZoom = 4.0;

  final TransformationController _transformationController =
      TransformationController();
  final GlobalKey _canvasViewportKey = GlobalKey();
  final GlobalKey _deviceFrameKey = GlobalKey();
  bool _deviceHovered = false;
  int selectedViewportIndex = 1;

  static const _viewports = [
    _PreviewViewport(
      name: 'Compact phone',
      width: 320,
      height: 568,
      icon: Icons.phone_android,
    ),
    _PreviewViewport(
      name: 'Phone',
      width: 390,
      height: 844,
      icon: Icons.phone_iphone,
    ),
    _PreviewViewport(
      name: 'Tablet',
      width: 768,
      height: 1024,
      icon: Icons.tablet,
    ),
    _PreviewViewport(
      name: 'Desktop',
      width: 1440,
      height: 900,
      icon: Icons.desktop_windows,
    ),
  ];

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: EnterpriseColors.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EnterpriseColors.border, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildToolbar(),
          Expanded(
            child: Listener(
              key: _canvasViewportKey,
              onPointerSignal: _handlePointerSignal,
              child: InteractiveViewer(
                transformationController: _transformationController,
                panEnabled: !_deviceHovered,
                scaleEnabled: !_deviceHovered,
                minScale: _minZoom,
                maxScale: _maxZoom,
                boundaryMargin: const EdgeInsets.all(200),
                trackpadScrollCausesScale: false,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: _viewports[selectedViewportIndex].width
                            .toDouble(),
                        height: _viewports[selectedViewportIndex].height
                            .toDouble(),
                        child: _buildDeviceFrame(
                          context,
                          _viewports[selectedViewportIndex],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: EnterpriseColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          bottom: BorderSide(color: EnterpriseColors.border, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.devices, size: 17, color: EnterpriseColors.selected),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'RESPONSIVE PREVIEW',
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: EnterpriseColors.textBright,
                letterSpacing: 0.7,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var index = 0; index < _viewports.length; index++)
                    _buildViewportSelector(index, _viewports[index]),
                ],
              ),
            ),
          ),
          _buildZoomButton(
            icon: Icons.remove,
            semanticLabel: 'Zoom out',
            onTap: () => _changeZoom(0.8),
          ),
          _buildZoomButton(
            icon: Icons.add,
            semanticLabel: 'Zoom in',
            onTap: () => _changeZoom(1.25),
          ),
          _buildZoomButton(
            icon: Icons.fit_screen,
            semanticLabel: 'Fit preview',
            onTap: () => _transformationController.value = Matrix4.identity(),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomButton({
    required IconData icon,
    required String semanticLabel,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
            child: Icon(icon, size: 19, color: EnterpriseColors.textMuted),
          ),
        ),
      ),
    );
  }

  void _changeZoom(double factor) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    final newScale = (currentScale * factor).clamp(_minZoom, _maxZoom);
    _transformationController.value = Matrix4.identity()
      ..scaleByDouble(newScale, newScale, newScale, 1);
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.trackpad ||
        _isPointerOverDevice(event.position)) {
      return;
    }

    final canvasContext = _canvasViewportKey.currentContext;
    final canvasRenderObject = canvasContext?.findRenderObject();
    if (canvasRenderObject is! RenderBox || !canvasRenderObject.hasSize) {
      return;
    }

    final localPosition = canvasRenderObject.globalToLocal(event.position);
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    final factor = (1 - event.scrollDelta.dy * 0.002).clamp(0.8, 1.25);
    final newScale = (currentScale * factor).clamp(_minZoom, _maxZoom);
    final scaleFactor = newScale / currentScale;

    _transformationController.value = Matrix4.identity()
      ..translateByDouble(localPosition.dx, localPosition.dy, 0, 1)
      ..scaleByDouble(scaleFactor, scaleFactor, scaleFactor, 1)
      ..translateByDouble(-localPosition.dx, -localPosition.dy, 0, 1)
      ..multiply(_transformationController.value);
  }

  bool _isPointerOverDevice(Offset globalPosition) {
    final renderObject = _deviceFrameKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return false;
    }

    final topLeft = renderObject.localToGlobal(Offset.zero);
    final bottomRight = renderObject.localToGlobal(
      renderObject.size.bottomRight(Offset.zero),
    );
    return Rect.fromPoints(topLeft, bottomRight).contains(globalPosition);
  }

  Widget _buildViewportSelector(int index, _PreviewViewport viewport) {
    final isSelected = selectedViewportIndex == index;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: GestureDetector(
        onTap: () => setState(() {
          selectedViewportIndex = index;
          _transformationController.value = Matrix4.identity();
        }),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? EnterpriseColors.selected.withAlpha(35)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected
                    ? EnterpriseColors.selected
                    : EnterpriseColors.border,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  viewport.icon,
                  size: 16,
                  color: isSelected
                      ? EnterpriseColors.selected
                      : EnterpriseColors.textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  '${viewport.name} ${viewport.width}×${viewport.height}',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 10,
                    color: isSelected
                        ? EnterpriseColors.textBright
                        : EnterpriseColors.textMuted,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceFrame(BuildContext context, _PreviewViewport viewport) {
    final isDesktop = viewport.width >= 1000;
    final radius = isDesktop ? 12.0 : 28.0;

    return MouseRegion(
      onEnter: (_) => _setDeviceHover(true),
      onExit: (_) => _setDeviceHover(false),
      child: Container(
        key: _deviceFrameKey,
        padding: EdgeInsets.all(isDesktop ? 8 : 10),
        decoration: BoxDecoration(
          color: const Color(0xFF08090C),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: EnterpriseColors.textMuted, width: 1.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(90),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isDesktop ? 5 : 20),
          child: SizedBox.expand(
            child: MediaQuery(
              data: MediaQueryData(
                size: Size(
                  viewport.width.toDouble(),
                  viewport.height.toDouble(),
                ),
              ),
              child: widget.preview,
            ),
          ),
        ),
      ),
    );
  }

  void _setDeviceHover(bool isHovering) {
    if (_deviceHovered == isHovering) {
      return;
    }
    setState(() {
      _deviceHovered = isHovering;
    });
  }
}

class _PreviewViewport {
  const _PreviewViewport({
    required this.name,
    required this.width,
    required this.height,
    required this.icon,
  });

  final String name;
  final int width;
  final int height;
  final IconData icon;
}
