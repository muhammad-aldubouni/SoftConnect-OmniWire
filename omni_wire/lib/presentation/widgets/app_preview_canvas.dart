import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:state_shell/material.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_all/webview_all.dart';
import 'package:webview_all_linux/webview_all_linux.dart'
    show LinuxWebViewController;

class AppPreviewCanvas extends StatefulWidget {
  const AppPreviewCanvas({
    super.key,
    required this.previewUrl,
    required this.isLoading,
    required this.error,
    required this.onReload,
  });

  final String? previewUrl;
  final bool isLoading;
  final String? error;
  final AsyncCallback onReload;

  @override
  State<AppPreviewCanvas> createState() => _AppPreviewCanvasState();
}

class _AppPreviewCanvasState extends State<AppPreviewCanvas> {
  late final WebViewController _webViewController;
  late final Future<void> _webViewReady;
  String? _webViewError;
  int selectedViewportIndex = 1;

  static const _minZoom = 0.1;
  static const _maxZoom = 3.0;

  /// Touchpad pinches, forwarded by the Linux runner.
  static const _nativePinch = MethodChannel('omni_wire/pinch');

  /// The canvas the pinches go to: a new one is made before the old one is
  /// disposed, which must not switch the new one off.
  static State? _pinchOwner;

  /// Chosen device scale, or null to fit the canvas.
  double? _zoom;

  /// The scale now on screen.
  double _scale = 1;
  double _pinched = 1;
  double? _pageZoom;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();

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
      height: 800,
      icon: Icons.phone_iphone,
    ),
    _PreviewViewport(
      name: 'Tablet',
      width: 768,
      height: 800,
      icon: Icons.tablet,
    ),
    _PreviewViewport(
      name: 'Desktop',
      width: 1440,
      height: 800,
      icon: Icons.desktop_windows,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _webViewController = WebViewController();
    _webViewReady = _configureWebView();
    unawaited(
      _webViewReady.catchError((Object error) {
        if (mounted) {
          setState(
            () => _webViewError = 'Could not initialize WebView: $error',
          );
        }
      }),
    );
  }

  /// Takes the pinches: another canvas may have had them since.
  void _claimPinch() {
    // A pinch made before this opened can leave an update waiting; skip it.
    var started = false;
    _pinchOwner = this;
    _nativePinch.setMethodCallHandler((call) async {
      // Kept alive behind other tabs, where a pinch is not meant for it.
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;
      final scale = call.arguments as double;
      if (call.method == 'start') {
        started = true;
        _pinched = scale;
      } else if (started) {
        _pinchTo(scale);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled && _pinchOwner != this) {
      _claimPinch();
    }
  }

  @override
  void dispose() {
    if (_pinchOwner == this) {
      _pinchOwner = null;
      _nativePinch.setMethodCallHandler(null);
    }
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AppPreviewCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.previewUrl != oldWidget.previewUrl) {
      _webViewError = null; // it was about the previous page
      if (widget.previewUrl != null) _loadPreview(widget.previewUrl!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildToolbar(),
          Expanded(child: _buildPreviewStage(context)),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      // Two rows: the sizes do not fit beside the zoom in a narrow canvas.
      padding: const EdgeInsets.fromLTRB(16, 6, 10, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: EnterpriseColors.border, width: 1.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            children: [
              Icon(Icons.devices, size: 17, color: EnterpriseColors.selected),
              const SizedBox(width: 8),
              Expanded(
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
              const SizedBox(width: 8),
              _zoomButton(Icons.remove, 'Zoom out', () => _zoomBy(1 / 1.25)),
              SizedBox(
                width: 42,
                child: Text(
                  '${(_scale * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 10,
                    color: EnterpriseColors.textMuted,
                  ),
                ),
              ),
              _zoomButton(Icons.add, 'Zoom in', () => _zoomBy(1.25)),
              _zoomButton(
                Icons.fit_screen,
                'Fit to canvas',
                () => setState(() => _zoom = null),
              ),
              _buildActionButton(
                icon: Icons.refresh,
                semanticLabel: 'Hot reload app',
                onTap: _reloadPreview,
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var index = 0; index < _viewports.length; index++)
                _buildViewportSelector(index, _viewports[index]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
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

  Widget _zoomButton(IconData icon, String tooltip, VoidCallback onPressed) =>
      IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        iconSize: 18,
        color: EnterpriseColors.textMuted,
        onPressed: onPressed,
        icon: Icon(icon),
      );

  void _zoomBy(double factor) => setState(() {
    _zoom = (_scale * factor).clamp(_minZoom, _maxZoom);
    _scale = _zoom!;
  });

  /// [scale] counts from the start of the gesture.
  void _pinchTo(double scale) {
    if (scale == _pinched) return;
    _zoomBy(scale / _pinched);
    _pinched = scale;
  }

  /// Ctrl + wheel zooms; a plain wheel keeps scrolling.
  void _onPointerSignal(PointerSignalEvent event) {
    final double factor;
    if (event is PointerScaleEvent) {
      factor = event.scale;
    } else if (event is PointerScrollEvent &&
        HardwareKeyboard.instance.isControlPressed) {
      factor = event.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1;
    } else {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _zoomBy(factor),
    );
  }

  Widget _buildPreviewStage(BuildContext context) {
    final viewport = _viewports[selectedViewportIndex];
    // The device plus its bezel.
    final width = viewport.width + 20.0;
    final height = viewport.height + 20.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = math
            .min(
              (constraints.maxWidth - 24) / width,
              (constraints.maxHeight - 24) / height,
            )
            .clamp(_minZoom, 1.0);
        final scale = _zoom ?? fit;
        if (scale != _scale) {
          _scale = scale;
          // The toolbar shows the percentage, so draw it again.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() {});
          });
        }

        // Linux draws the web view natively, where Flutter cannot scale it:
        // resize the frame and let the page zoom instead.
        final Widget device;
        if (Platform.isLinux) {
          _setPageZoom(scale);
          device = _buildDeviceFrame(context, viewport, scale);
        } else {
          device = FittedBox(
            child: SizedBox(
              width: width,
              height: height,
              child: _buildDeviceFrame(context, viewport, 1),
            ),
          );
        }

        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            // Drag beside the device to move around when zoomed in.
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: Scrollbar(
            controller: _vertical,
            child: Scrollbar(
              controller: _horizontal,
              notificationPredicate: (notification) => notification.depth == 1,
              child: SingleChildScrollView(
                controller: _vertical,
                child: SingleChildScrollView(
                  controller: _horizontal,
                  scrollDirection: Axis.horizontal,
                  // Inside the scroll views, so it gets the wheel first.
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerSignal: _onPointerSignal,
                    onPointerPanZoomStart: (_) => _pinched = 1,
                    onPointerPanZoomUpdate: (event) => _pinchTo(event.scale),
                    child: SizedBox(
                      width: math.max(width * scale, constraints.maxWidth),
                      height: math.max(height * scale, constraints.maxHeight),
                      child: Center(
                        child: SizedBox(
                          width: width * scale,
                          height: height * scale,
                          child: device,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _setPageZoom(double scale) {
    if (_pageZoom == scale) return;
    _pageZoom = scale;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await _webViewReady;
        final platform = _webViewController.platform;
        if (mounted &&
            _pageZoom == scale &&
            platform is LinuxWebViewController) {
          await platform.setZoomFactor(scale);
        }
      } catch (error) {
        if (mounted) {
          setState(() => _webViewError = 'Could not zoom the preview: $error');
        }
      }
    });
  }

  Widget _buildViewportSelector(int index, _PreviewViewport viewport) {
    final isSelected = selectedViewportIndex == index;
    return GestureDetector(
      onTap: () => setState(() {
        selectedViewportIndex = index;
        _zoom = null;
      }),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? EnterpriseColors.selected
                : EnterpriseColors.field,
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
                    ? EnterpriseColors.onSelected
                    : EnterpriseColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                '${viewport.name} ${viewport.width}×${viewport.height}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 10,
                  color: isSelected
                      ? EnterpriseColors.onSelected
                      : EnterpriseColors.textMuted,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceFrame(
    BuildContext context,
    _PreviewViewport viewport,
    double scale,
  ) {
    final isDesktop = viewport.width >= 1000;
    final radius = (isDesktop ? 12.0 : 28.0) * scale;
    final framePadding = (isDesktop ? 8.0 : 10.0) * scale;
    final borderWidth = 1.8 * scale;

    return Container(
      padding: EdgeInsets.all(framePadding),
      decoration: BoxDecoration(
        color: const Color(
          0xFF08090C,
        ), // Solid bezel background matches rounded corners
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: EnterpriseColors.textMuted,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(90),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: SizedBox.expand(
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(viewport.width.toDouble(), viewport.height.toDouble()),
          ),
          child: _buildPreviewContent(),
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    // Without a URL, a page error is left over from a server that was stopped.
    if (_webViewError != null && widget.previewUrl != null) {
      return _buildMessage(_webViewError!);
    }
    if (widget.previewUrl != null) {
      return WebViewWidget(controller: _webViewController);
    }
    final error = widget.error;
    if (error != null && !widget.isLoading) return _buildMessage(error);
    // Also the moment before the preview starts: nothing has failed yet.
    return Center(
      child: CircularProgressIndicator(color: EnterpriseColors.selected),
    );
  }

  Widget _buildMessage(String message) => ColoredBox(
    color: EnterpriseColors.surface,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          message,
          style: GoogleFonts.jetBrainsMono(
            fontSize: 10,
            color: EnterpriseColors.danger,
          ),
        ),
      ),
    ),
  );

  Future<void> _configureWebView() async {
    await _webViewController.setJavaScriptMode(JavaScriptMode.unrestricted);
    // Only the canvas zooms; this stops the web view's own Ctrl + wheel and keys.
    await _webViewController.enableZoom(false);
    await _webViewController.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) {
            setState(() => _webViewError = null);
          }
        },
        onWebResourceError: (error) {
          if ((error.isForMainFrame ?? true) && mounted) {
            setState(
              () => _webViewError =
                  'Could not load the Flutter Web preview:\n'
                  '${error.description}',
            );
          }
        },
      ),
    );
    final url = widget.previewUrl;
    if (url != null) {
      await _webViewController.loadRequest(Uri.parse(url));
    }
  }

  Future<void> _loadPreview(String url) async {
    try {
      await _webViewReady;
      if (mounted && widget.previewUrl == url) {
        await _webViewController.loadRequest(Uri.parse(url));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _webViewError = 'Could not load preview URL: $error');
      }
    }
  }

  void _reloadPreview() {
    setState(() => _webViewError = null);
    final url = widget.previewUrl;
    if (url != null) {
      unawaited(_loadPreview(url));
    }
    unawaited(widget.onReload());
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
