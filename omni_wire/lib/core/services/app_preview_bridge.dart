import 'package:dart_eval/dart_eval_bridge.dart';
import 'package:dart_eval/stdlib/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_eval/widgets.dart';
import 'package:state_shell/material.dart' as material_ui;
import 'package:state_shell/nebula_mist.dart' as nebula;
import 'package:state_shell/state_shell.dart';

const appPreviewBridgeUri =
    'package:omni_wire/core/services/app_preview_bridge_api.dart';

class AppPreviewBridgePlugin implements EvalPlugin {
  static const _widgetType = BridgeTypeRef(
    BridgeTypeSpec('package:flutter/src/widgets/framework.dart', 'Widget'),
  );
  static const _functionType = BridgeTypeRef(CoreTypes.function);
  static const _listType = BridgeTypeRef(CoreTypes.list);
  static const _boolType = BridgeTypeRef(CoreTypes.bool);
  static const _intType = BridgeTypeRef(CoreTypes.int);
  static const _doubleType = BridgeTypeRef(CoreTypes.double);
  static const _stringType = BridgeTypeRef(CoreTypes.string);
  static const _iconDataType = BridgeTypeRef(
    BridgeTypeSpec('package:flutter/src/widgets/icon_data.dart', 'IconData'),
  );
  static const _textType = BridgeTypeRef(
    BridgeTypeSpec('package:flutter/src/widgets/text.dart', 'Text'),
  );

  @override
  String get identifier => 'omni_wire_preview_bridge';

  @override
  void configureForCompile(BridgeDeclarationRegistry registry) {
    registry
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewResponsiveGrid',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter(
                'children',
                BridgeTypeAnnotation(_listType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewProfileAvatar',
          BridgeFunctionDef(returns: BridgeTypeAnnotation(_widgetType)),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewAppBarTitle',
          BridgeFunctionDef(returns: BridgeTypeAnnotation(_textType)),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewThemeIcon',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter('isDark', BridgeTypeAnnotation(_boolType), false),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewAnimatedShimmer',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter(
                'child',
                BridgeTypeAnnotation(_widgetType),
                false,
              ),
              BridgeParameter('isDark', BridgeTypeAnnotation(_boolType), false),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeSystemOverview',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter(
                'activeCount',
                BridgeTypeAnnotation(_intType),
                false,
              ),
              BridgeParameter(
                'totalCount',
                BridgeTypeAnnotation(_intType),
                false,
              ),
              BridgeParameter(
                'loadFactor',
                BridgeTypeAnnotation(_doubleType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeEnergyManagement',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter(
                'totalPower',
                BridgeTypeAnnotation(_stringType),
                false,
              ),
              BridgeParameter(
                'loadFactor',
                BridgeTypeAnnotation(_doubleType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeToggleCard',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter('name', BridgeTypeAnnotation(_stringType), false),
              BridgeParameter(
                'status',
                BridgeTypeAnnotation(_stringType),
                false,
              ),
              BridgeParameter(
                'icon',
                BridgeTypeAnnotation(_iconDataType),
                false,
              ),
              BridgeParameter(
                'isSwitchedOn',
                BridgeTypeAnnotation(_boolType),
                false,
              ),
              BridgeParameter(
                'onToggle',
                BridgeTypeAnnotation(_functionType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeSliderCard',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter('name', BridgeTypeAnnotation(_stringType), false),
              BridgeParameter(
                'status',
                BridgeTypeAnnotation(_stringType),
                false,
              ),
              BridgeParameter(
                'value',
                BridgeTypeAnnotation(_doubleType),
                false,
              ),
              BridgeParameter('max', BridgeTypeAnnotation(_doubleType), false),
              BridgeParameter('min', BridgeTypeAnnotation(_doubleType), false),
              BridgeParameter(
                'icon',
                BridgeTypeAnnotation(_iconDataType),
                false,
              ),
              BridgeParameter(
                'isConnected',
                BridgeTypeAnnotation(_boolType),
                false,
              ),
              BridgeParameter(
                'onToggle',
                BridgeTypeAnnotation(_functionType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeTabsSelector',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter('rooms', BridgeTypeAnnotation(_listType), false),
              BridgeParameter(
                'selectedIndex',
                BridgeTypeAnnotation(_intType),
                false,
              ),
              BridgeParameter(
                'onRoomSelected',
                BridgeTypeAnnotation(_functionType),
                false,
              ),
            ],
          ),
        ),
      )
      ..defineBridgeTopLevelFunction(
        BridgeFunctionDeclaration(
          appPreviewBridgeUri,
          'previewNativeSceneShortcut',
          BridgeFunctionDef(
            returns: BridgeTypeAnnotation(_widgetType),
            params: [
              BridgeParameter(
                'title',
                BridgeTypeAnnotation(_stringType),
                false,
              ),
              BridgeParameter(
                'icon',
                BridgeTypeAnnotation(_iconDataType),
                false,
              ),
              BridgeParameter(
                'isActive',
                BridgeTypeAnnotation(_boolType),
                false,
              ),
              BridgeParameter(
                'onTap',
                BridgeTypeAnnotation(_functionType),
                false,
              ),
            ],
          ),
        ),
      );
  }

  @override
  void configureForRuntime(Runtime runtime) {
    runtime
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewResponsiveGrid',
        _previewResponsiveGrid,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewProfileAvatar',
        _previewProfileAvatar,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewAppBarTitle',
        _previewAppBarTitle,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewThemeIcon',
        _previewThemeIcon,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewAnimatedShimmer',
        _previewAnimatedShimmer,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeSystemOverview',
        _previewNativeSystemOverview,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeEnergyManagement',
        _previewNativeEnergyManagement,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeToggleCard',
        _previewNativeToggleCard,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeSliderCard',
        _previewNativeSliderCard,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeTabsSelector',
        _previewNativeTabsSelector,
      )
      ..registerBridgeFunc(
        appPreviewBridgeUri,
        'previewNativeSceneShortcut',
        _previewNativeSceneShortcut,
      );
  }

  static $Value? _previewResponsiveGrid(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) {
    final children = (args[0]!.$reified as List).cast<Widget>();
    return $Widget.wrap(
      GridView.extent(
        maxCrossAxisExtent: 530,
        mainAxisExtent: 200,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.25,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        children: children,
      ),
    );
  }

  static $Value? _previewProfileAvatar(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: CircleAvatar(
        radius: 16,
        child: ClipOval(
          child: Image.network(
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=80&q=80',
            width: 32,
            height: 32,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.person, size: 20),
          ),
        ),
      ),
    ),
  );

  static $Value? _previewAppBarTitle(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    Builder(
      builder: (context) {
        final textColor = Theme.of(context).textTheme.titleMedium?.color;
        final secondaryColor = Theme.of(context).textTheme.bodySmall?.color;
        final primaryGradient = Theme.of(context).brightness == Brightness.dark
            ? const [
                Color(0xFF1D4ED8),
                Color(0xFF364FDE),
                Color.fromARGB(255, 91, 58, 237),
              ]
            : const [
                Color(0xFF4F46E5),
                Color.fromARGB(255, 105, 70, 229),
                Color.fromARGB(255, 110, 66, 214),
              ];
        return Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: primaryGradient),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.blur_on_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cosmic Home',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'Air Quality: Excellent',
                  style: TextStyle(fontSize: 11, color: secondaryColor),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  static $Value? _previewThemeIcon(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) {
    final isDark = args[0]!.$value as bool;
    return $Widget.wrap(
      Builder(
        builder: (context) => Icon(
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          color: Theme.of(context).iconTheme.color,
        ),
      ),
    );
  }

  static $Value? _previewAnimatedShimmer(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) {
    final child = args[0]!.$value as Widget;
    final isDark = args[1]!.$value as bool;
    return $Widget.wrap(
      child
          .animate(onComplete: (controller) => controller.repeat(reverse: true))
          .shimmer(
            duration: const Duration(seconds: 14),
            color: isDark
                ? const Color.fromARGB(36, 0, 0, 0)
                : const Color.fromARGB(62, 218, 225, 240),
          ),
    );
  }

  static $Value? _previewNativeSystemOverview(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.SystemOverviewCard(
        activeCount: args[0]!.$value as int,
        totalCount: args[1]!.$value as int,
        loadFactor: args[2]!.$value as double,
      ),
    ),
  );

  static $Value? _previewNativeEnergyManagement(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.EnergyManagementCard(
        totalPower: args[0]!.$value as String,
        loadFactor: args[1]!.$value as double,
      ),
    ),
  );

  static $Value? _previewNativeToggleCard(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.ToggleSmartDeviceCard(
        name: args[0]!.$value as String,
        status: args[1]!.$value as String,
        icon: args[2]!.$value as IconData,
        isSwitchedOn: args[3]!.$value as bool,
        onToggle: (value) =>
            (args[4]! as EvalCallable).call(runtime, null, [$bool(value)]),
      ),
    ),
  );

  static $Value? _previewNativeSliderCard(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.SliderSmartDeviceCard(
        name: args[0]!.$value as String,
        status: args[1]!.$value as String,
        value: args[2]!.$value as double,
        max: args[3]!.$value as double,
        min: args[4]!.$value as double,
        icon: args[5]!.$value as IconData,
        isConnected: args[6]!.$value as bool,
        onToggle: (value) =>
            (args[7]! as EvalCallable).call(runtime, null, [$double(value)]),
      ),
    ),
  );

  static $Value? _previewNativeTabsSelector(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.TabsSelector(
        rooms: (args[0]!.$reified as List).cast<String>(),
        selectedIndex: args[1]!.$value as int,
        onRoomSelected: (index) =>
            (args[2]! as EvalCallable).call(runtime, null, [$int(index)]),
      ),
    ),
  );

  static $Value? _previewNativeSceneShortcut(
    Runtime runtime,
    $Value? target,
    List<$Value?> args,
  ) => $Widget.wrap(
    _withMaterialUi(
      nebula.SceneShortcutWidget(
        title: args[0]!.$value as String,
        icon: args[1]!.$value as IconData,
        isActive: args[2]!.$value as bool,
        onTap: () => (args[3]! as EvalCallable).call(runtime, null, []),
      ),
    ),
  );

  static Widget _withMaterialUi(Widget child) => Builder(
    builder: (context) => material_ui.Theme(
      data: Theme.of(context).brightness == Brightness.dark
          ? nebula.GradientHomeTheme.darkTheme
          : nebula.GradientHomeTheme.lightTheme,
      child: material_ui.Material(
        type: material_ui.MaterialType.transparency,
        child: child,
      ),
    ),
  );
}
