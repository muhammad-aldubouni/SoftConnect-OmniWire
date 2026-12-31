import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/presentation/widgets/app_preview_canvas.dart';
import 'package:state_shell/material.dart';
import 'package:webview_all_linux/webview_all_linux.dart';

void main() {
  testWidgets('waiting for the preview is not an error', (tester) async {
    LinuxWebViewPlatform.registerWith();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppPreviewCanvas(
            previewUrl: null,
            isLoading: false,
            error: null,
            onReload: () async {},
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
  });

  testWidgets('zoom in, zoom out and fit', (tester) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // No native web view here; the canvas shows why and still zooms.
    LinuxWebViewPlatform.registerWith();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppPreviewCanvas(
            previewUrl: null,
            isLoading: false,
            error: 'no preview',
            onReload: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    int percent() {
      final text = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && (w.data?.endsWith('%') ?? false),
        ),
      );
      return int.parse(text.data!.replaceAll('%', ''));
    }

    final fitted = percent();
    expect(fitted, lessThan(100));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
    }
    expect(percent(), greaterThan(fitted * 2));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pumpAndSettle();
    expect(percent(), lessThan(fitted * 2));
    await tester.tap(find.byTooltip('Fit to canvas'));
    await tester.pumpAndSettle();
    expect(percent(), fitted);

    // Two fingers on a touchpad, beside the device.
    final stage = tester.getRect(find.byType(AppPreviewCanvas));
    final beside = Offset(stage.left + 30, stage.center.dy);
    final pinch = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await pinch.panZoomStart(beside);
    await pinch.panZoomUpdate(beside, scale: 1.3);
    await pinch.panZoomUpdate(beside, scale: 2);
    await pinch.panZoomEnd();
    await tester.pumpAndSettle();
    expect(percent(), closeTo(fitted * 2, 2));

    // On Linux the runner sends every pinch here instead.
    await tester.tap(find.byTooltip('Fit to canvas'));
    await tester.pumpAndSettle();
    for (final (method, scale) in [('start', 1.0), ('update', 2.0)]) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'omni_wire/pinch',
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, scale)),
        null,
      );
    }
    await tester.pumpAndSettle();
    expect(percent(), closeTo(fitted * 2, 2));
  });

  testWidgets('a rebuilt preview still takes the pinch', (tester) async {
    LinuxWebViewPlatform.registerWith();
    Widget canvas(String key) => MaterialApp(
      home: Scaffold(
        body: AppPreviewCanvas(
          key: ValueKey(key),
          previewUrl: null,
          isLoading: false,
          error: 'no preview',
          onReload: () async {},
        ),
      ),
    );
    await tester.pumpWidget(canvas('first'));
    await tester.pumpAndSettle();
    // Another project: the new canvas is made before the old one is disposed.
    await tester.pumpWidget(canvas('second'));
    await tester.pumpAndSettle();

    String percent() => tester
        .widget<Text>(
          find.byWidgetPredicate(
            (w) => w is Text && (w.data?.endsWith('%') ?? false),
          ),
        )
        .data!;
    final fitted = percent();
    for (final (method, scale) in [('start', 1.0), ('update', 2.0)]) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'omni_wire/pinch',
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, scale)),
        null,
      );
    }
    await tester.pumpAndSettle();
    expect(percent(), isNot(fitted));
  });
}
