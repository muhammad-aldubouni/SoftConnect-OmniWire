import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:state_shell/material.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_all/webview_all.dart';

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
  final GlobalKey _deviceFrameKey = GlobalKey();
  final GlobalKey _previewWidgetKey = GlobalKey();
  late final WebViewController _webViewController;
  late final Future<void> _webViewReady;
  String? _webViewError;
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

  @override
  void didUpdateWidget(covariant AppPreviewCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.previewUrl != oldWidget.previewUrl &&
        widget.previewUrl != null) {
      _loadPreview(widget.previewUrl!);
    }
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
          Expanded(child: _buildPreviewStage(context)),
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
          const SizedBox(width: 8),
          _buildActionButton(
            icon: Icons.refresh,
            semanticLabel: 'Hot reload app',
            onTap: _reloadPreview,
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

  /// constrained: false ensures the device frame holds its exact intrinsic viewport size
  /// even when the application window is smaller, allowing smooth panning.
  Widget _buildPreviewStage(BuildContext context) {
    final viewport = _viewports[selectedViewportIndex];

    return InteractiveViewer(
      panEnabled: !_deviceHovered,
      scaleEnabled:
          false, // Prevents matrix scaling/transformations to keep Linux WebView visible
      constrained:
          false, // Prevents the window size from shrinking or squishing the device frame
      boundaryMargin: const EdgeInsets.all(double.infinity),
      child: Padding(
        padding: const EdgeInsets.all(64),
        child: SizedBox(
          width: viewport.width.toDouble(),
          height: viewport.height.toDouble(),
          child: _buildDeviceFrame(context, viewport),
        ),
      ),
    );
  }

  Widget _buildViewportSelector(int index, _PreviewViewport viewport) {
    final isSelected = selectedViewportIndex == index;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: GestureDetector(
        onTap: () => setState(() {
          selectedViewportIndex = index;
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
    final framePadding = isDesktop ? 8.0 : 10.0;
    const borderWidth = 1.8;

    return MouseRegion(
      onEnter: (_) => _setDeviceHover(true),
      onExit: (_) => _setDeviceHover(false),
      child: Container(
        key: _deviceFrameKey,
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
            child: KeyedSubtree(
              key: _previewWidgetKey,
              child: _buildPreviewContent(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    if (_webViewError != null) {
      return _buildMessage(_webViewError!);
    }
    if (widget.previewUrl != null) {
      return WebViewWidget(controller: _webViewController);
    }
    if (widget.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: EnterpriseColors.selected),
      );
    }
    return _buildMessage(
      widget.error ?? 'Set a Flutter project in the preview configuration.',
    );
  }

  Widget _buildMessage(String message) => ColoredBox(
    color: const Color(0xFF211416),
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          message,
          style: GoogleFonts.jetBrainsMono(
            fontSize: 10,
            color: const Color(0xFFFFA6A6),
          ),
        ),
      ),
    ),
  );

  Future<void> _configureWebView() async {
    await _webViewController.setJavaScriptMode(JavaScriptMode.unrestricted);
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
