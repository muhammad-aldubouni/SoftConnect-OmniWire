# OmniWire Project Guide

## Project overview

OmniWire is a Flutter desktop-oriented visual builder for composing automation
workflows and previewing a Flutter app inside a responsive device canvas. The
current interface has two main work areas:

- **Visual Canvas** displays workflow triggers, nested conditions, and actions.
- **App Builder** compiles Dart source from `omni_wire/lib/core/app_builder/` and
  shows the resulting widget in phone, tablet, or desktop dimensions.

The repository uses a layered structure. `domain/` contains the core app
entities and repository contracts. `data/` converts external component/project
data into those entities. `presentation/` contains screens, view models, and
reusable UI. `core/` holds app startup, dependency registration, shared
services, themes, and preview-specific support.

```text
lib/main.dart
  -> core/app.dart
      -> services/di/services_registeration.dart
      -> presentation/views/ide_shell_screen.dart
          -> Visual Canvas
              -> viewmodels/embedded_code_builder_viewmodel.dart
              -> domain/use_cases/get_components_usecase.dart
              -> data/repositories/components_data_repo_imp.dart
              -> data/data_sources/components_datasource_imp.dart
          -> App Builder
              -> viewmodels/app_builder_viewmodel.dart
              -> services/app_preview_compiler_service.dart
              -> core/app_builder/app.dart (interpreted preview entry)
              -> widgets/app_preview_canvas.dart
```

## Running and extending the project

The Flutter package and its `pubspec.yaml` are in [`omni_wire/`](./omni_wire/).
Run Flutter commands from that directory. The app starts at
[`main.dart`](./omni_wire/lib/main.dart), which delegates startup to
[`core/app.dart`](./omni_wire/lib/core/app.dart).

To change the interpreted live preview, edit `omni_wire/lib/core/app_builder/`.
The default entry function is `buildPreview()` in `app.dart`; it must return a
Flutter `Widget`. Keep APIs used there within the interpreter's supported
surface, or implement host-side support in the preview bridge. The bridge lets
the preview retain selected native Flutter and `state_shell` widgets without
interpreting all their package source.

Component definitions are currently read from a local `components/` directory,
and the configured path is absolute in the component data source. Project
persistence is only a mock implementation at present: saving writes a local
example JSON file, while loading returns an empty map. These are implementation
details to revisit before distributing the app or relying on project save/load.

## `lib/` file reference

### Application entry and core

| File | Purpose |
| --- | --- |
| [`main.dart`](./omni_wire/lib/main.dart) | Dart/Flutter process entry point. Calls `startApp()` and keeps `main()` otherwise minimal. |
| [`core/app.dart`](./omni_wire/lib/core/app.dart) | Application startup: registers services, gets the shared `App` shell, configures the app theme, localization delegates and supported locale, and launches the IDE shell screen. |
| [`core/enums/logical_operation.dart`](./omni_wire/lib/core/enums/logical_operation.dart) | Defines the two condition-group operators, `and` and `or`, used by workflow conditions and their UI. |
| [`core/themeing/themes.dart`](./omni_wire/lib/core/themeing/themes.dart) | Central palette for the IDE/workflow-builder UI. `EnterpriseColors` exposes colors for surfaces, borders, text, operators, selection, and accents, controlled by the static `isDark` flag. |
| [`core/services/di/services_registeration.dart`](./omni_wire/lib/core/services/di/services_registeration.dart) | Configures GetIt registrations for the app shell, preview compiler/config/view model, component data source/repository/use case, and IDE/workflow view models. Presentation code resolves dependencies from this container. |

### Live app preview

| File | Purpose |
| --- | --- |
| [`core/services/app_preview_source_config.dart`](./omni_wire/lib/core/services/app_preview_source_config.dart) | Holds the preview source directory, package and entry-point names, package-config path, and options for loading interpreted dependency sources. |
| [`core/services/app_preview_compiler_service.dart`](./omni_wire/lib/core/services/app_preview_compiler_service.dart) | Watches preview Dart files, loads the configured source tree, resolves requested/transitive package sources, configures `dart_eval` and `flutter_eval`, applies compatibility shims, executes the entry function, and checks that it returns a Flutter widget. |
| [`core/services/app_preview_bridge_api.dart`](./omni_wire/lib/core/services/app_preview_bridge_api.dart) | Declares the preview-only functions visible to interpreted app source. These signatures separate interpreter-friendly calls from host-only widget implementations. |
| [`core/services/app_preview_bridge.dart`](./omni_wire/lib/core/services/app_preview_bridge.dart) | Implements and registers those bridge functions. It builds the responsive grid and app-bar pieces, forwards callbacks, and wraps native `state_shell` cards and controls in the material theme/context they need. This preserves richer UI without compiling all of `state_shell` inside `dart_eval`. |
| [`core/app_builder/app.dart`](./omni_wire/lib/core/app_builder/app.dart) | Interpreted `CosmicHomeApp` entry. Defines the preview `MaterialApp`, theme toggle and state, app bar, room selector, responsive controls, and quick-run scenario interactions. `buildPreview()` is the function invoked by the preview compiler. |
| [`core/app_builder/app_builder_controls.dart`](./omni_wire/lib/core/app_builder/app_builder_controls.dart) | Interpreter-compatible declarations for the preview’s state-shell-themed cards, room selector and quick-scenario widgets. Calls the host bridge for implementations that cannot safely run in interpreted source. |
| [`core/app_builder/app_builder_theme.dart`](./omni_wire/lib/core/app_builder/app_builder_theme.dart) | Shared preview theme-mode flag used to coordinate theme-dependent helpers inside the interpreted app. |

### Domain layer

Entities represent app concepts and are independent of JSON parsing and widget
rendering. Repository interfaces and the use case define how presentation code
requests data.

| File | Purpose |
| --- | --- |
| [`domain/entities/code_block.dart`](./omni_wire/lib/domain/entities/code_block.dart) | Represents a named code snippet and its configurable selections. `getCopy()` substitutes `<id>` placeholders when duplicating a block. |
| [`domain/entities/component.dart`](./omni_wire/lib/domain/entities/component.dart) | Describes a reusable automation component, including its libraries, includes, globals, setup block, actions, and triggers. Also supports ID-based copying. |
| [`domain/entities/condition_group.dart`](./omni_wire/lib/domain/entities/condition_group.dart) | Models a condition tree node with an AND/OR operation and nested/dynamic conditions. |
| [`domain/entities/project.dart`](./omni_wire/lib/domain/entities/project.dart) | Aggregates a project’s name/path, components, workflows, controls, and code sections; provides a `copyWith`-style constructor. |
| [`domain/entities/selection.dart`](./omni_wire/lib/domain/entities/selection.dart) | Represents a configurable parameter on a code block, including input type, optional range/options, replacement token, and current value. |
| [`domain/entities/workflow.dart`](./omni_wire/lib/domain/entities/workflow.dart) | Holds a workflow’s name, trigger conditions, and action blocks. Its ID is derived from the name and object hash. |
| [`domain/repositories/components_data_repo.dart`](./omni_wire/lib/domain/repositories/components_data_repo.dart) | Contract for asynchronously retrieving component entities. |
| [`domain/repositories/project_repo.dart`](./omni_wire/lib/domain/repositories/project_repo.dart) | Contract for loading and saving a project by path. |
| [`domain/use_cases/get_components_usecase.dart`](./omni_wire/lib/domain/use_cases/get_components_usecase.dart) | Encapsulates retrieval of component entities through the repository; currently logs errors and returns an empty list if retrieval fails. |

### Data layer

The data layer translates between external maps/JSON and domain entities. Models
hold serialization logic; repositories adapt data sources to domain contracts.

| File | Purpose |
| --- | --- |
| [`data/data_sources/components_datasource.dart`](./omni_wire/lib/data/data_sources/components_datasource.dart) | Contract for fetching component documents as maps. |
| [`data/data_sources/components_datasource_imp.dart`](./omni_wire/lib/data/data_sources/components_datasource_imp.dart) | Reads JSON files from the configured local component directory and returns decoded maps. The directory is currently hard-coded to an absolute development-machine path. |
| [`data/data_sources/project_data_source.dart`](./omni_wire/lib/data/data_sources/project_data_source.dart) | Contract for saving and loading serialized project maps. |
| [`data/data_sources/project_data_source_imp.dart`](./omni_wire/lib/data/data_sources/project_data_source_imp.dart) | Placeholder/mock project source. Saving writes `project-example.json` in the current directory; loading currently returns an empty map. |
| [`data/models/code_block_model.dart`](./omni_wire/lib/data/models/code_block_model.dart) | JSON adapter for code blocks and their selections; converts between JSON, `CodeBlockModel`, and the domain `CodeBlock`. |
| [`data/models/component_model.dart`](./omni_wire/lib/data/models/component_model.dart) | JSON adapter for component metadata and its nested code blocks; converts to/from the domain `Component`. |
| [`data/models/condition_group_model.dart`](./omni_wire/lib/data/models/condition_group_model.dart) | Serializes nested condition trees, operations, code-block conditions, and nested lists/maps; converts those structures to and from domain values. |
| [`data/models/project_model.dart`](./omni_wire/lib/data/models/project_model.dart) | Serializes a whole project, including components, workflows, controls, and sections; converts between JSON, model objects, and the domain project. |
| [`data/models/selection_model.dart`](./omni_wire/lib/data/models/selection_model.dart) | Serializes a selection’s input metadata and optional tuple-valued choices; converts to/from the domain `Selection`. |
| [`data/models/workflow_model.dart`](./omni_wire/lib/data/models/workflow_model.dart) | Serializes workflow actions, conditions, name, and ID; converts between a workflow model and the domain `Workflow`. |
| [`data/repositories/components_data_repo_imp.dart`](./omni_wire/lib/data/repositories/components_data_repo_imp.dart) | Implements the component repository by fetching maps from its data source and converting them into domain entities with `ComponentModel`. |
| [`data/repositories/project_repo_imp.dart`](./omni_wire/lib/data/repositories/project_repo_imp.dart) | Implements project repository operations by translating through `ProjectModel` and the injected project data source. |

### Presentation view models

| File | Purpose |
| --- | --- |
| [`presentation/viewmodels/app_builder_viewmodel.dart`](./omni_wire/lib/presentation/viewmodels/app_builder_viewmodel.dart) | Owns preview compilation state, errors and stack traces. Starts compilation, watches source changes, debounces recompiles, notifies listeners, and cancels its timer/subscription when disposed. |
| [`presentation/viewmodels/embedded_code_builder_viewmodel.dart`](./omni_wire/lib/presentation/viewmodels/embedded_code_builder_viewmodel.dart) | Holds observable component/workflow collections and readiness state for the visual workflow builder. Loads components using `GetComponentsUsecase` and provides an operation for adding a copied component. |
| [`presentation/viewmodels/ide_shell_viewmodel.dart`](./omni_wire/lib/presentation/viewmodels/ide_shell_viewmodel.dart) | Tracks which IDE work-area tab is active and provides actions for switching to the visual builder or app builder. |

### Presentation screens

| File | Purpose |
| --- | --- |
| [`presentation/views/ide_shell_screen.dart`](./omni_wire/lib/presentation/views/ide_shell_screen.dart) | Main IDE shell screen. Composes the top navigation, canvas/tab header, and the selected visual or app-builder screen. |
| [`presentation/views/embedded_code_builder.dart`](./omni_wire/lib/presentation/views/embedded_code_builder.dart) | Connects the embedded-builder view model to the visual workflow canvas and shared action sidebar; displays a loading indicator until component data is ready. |
| [`presentation/views/app_builder.dart`](./omni_wire/lib/presentation/views/app_builder.dart) | Connects the app-builder view model to the source watcher/compiler, responsive preview canvas, and sidebar. Displays compilation progress or diagnostic details when preview compilation fails. |

### Presentation widgets

| File | Purpose |
| --- | --- |
| [`presentation/widgets/app_preview_canvas.dart`](./omni_wire/lib/presentation/widgets/app_preview_canvas.dart) | Frames the live app preview at selectable compact-phone, phone, tablet, and desktop viewport sizes. Provides fit/zoom controls, pan/zoom interaction, and disables canvas panning while the pointer is over the rendered device. |
| [`presentation/widgets/blurred_container.dart`](./omni_wire/lib/presentation/widgets/blurred_container.dart) | Reusable clipped glass-style panel using a backdrop blur, translucent palette colors, and a repeating shimmer animation. |
| [`presentation/widgets/button.dart`](./omni_wire/lib/presentation/widgets/button.dart) | Shared outlined action button styled with the project palette and JetBrains Mono font. |
| [`presentation/widgets/canvas_header.dart`](./omni_wire/lib/presentation/widgets/canvas_header.dart) | Builds the work-area tab header and binds its buttons to `IdeShellViewmodel` state. |
| [`presentation/widgets/code_block_view.dart`](./omni_wire/lib/presentation/widgets/code_block_view.dart) | Renders a code-block tile and its selection labels/values; used for trigger and action items on the workflow canvas. |
| [`presentation/widgets/condition_group_view.dart`](./omni_wire/lib/presentation/widgets/condition_group_view.dart) | Displays a bordered AND/OR condition group with nested child widgets and controls for adding a condition or group. |
| [`presentation/widgets/navigation_bar.dart`](./omni_wire/lib/presentation/widgets/navigation_bar.dart) | Builds the IDE’s top brand/version bar. |
| [`presentation/widgets/resizeable_container.dart`](./omni_wire/lib/presentation/widgets/resizeable_container.dart) | Stateful container with a draggable edge handle for adjusting the sidebar width. |
| [`presentation/widgets/side_bar.dart`](./omni_wire/lib/presentation/widgets/side_bar.dart) | Builds the shared right-side action/inspector panel, including its resizable frame and modal-sheet affordance. |
| [`presentation/widgets/workflow_canvas.dart`](./omni_wire/lib/presentation/widgets/workflow_canvas.dart) | Builds the workflow list and each workflow’s visual WHEN/THEN composition: nested conditions on one side, action blocks on the other, with a connector between them. |

## `pubspec.yaml` guide

The Flutter package manifest is [`omni_wire/pubspec.yaml`](./omni_wire/pubspec.yaml).
It identifies the package, constrains the Dart SDK, declares direct runtime and
development dependencies, and configures Flutter assets/fonts behavior.

### Package identity and SDK

- `name: omni_wire` is the package import name used by `package:omni_wire/...`
  imports.
- `description` is still the Flutter scaffold placeholder and can be replaced
  with a maintained project summary.
- `publish_to: 'none'` prevents accidental publication to pub.dev.
- `version: 0.1.0+1` is the app/package version and build number.
- `environment.sdk: ^3.12.2` limits dependency resolution to compatible Dart
  SDK versions in the 3.12 major/minor line and later compatible releases.

### Runtime dependencies

| Dependency | Why it is present |
| --- | --- |
| `flutter` (SDK) | Core framework used throughout the app for widgets, rendering, gestures, and application startup. |
| `flutter_localizations` (SDK) | Supplies Flutter localization delegates; `core/app.dart` registers Material localization delegates and supported locales. |
| `get_it` | Service locator used by `services/di/services_registeration.dart` to construct and share repositories, use cases, and view models. |
| `state_shell` (Git) | Provides the app shell/theme integration and observable state APIs used by the IDE, plus the `material_ui`, `nebula_mist`, and animation exports used by the UI and preview bridge. This is pinned by Git URL rather than a pub.dev version. |
| `google_fonts` | Supplies the JetBrains Mono typeface used across IDE controls, labels, and diagnostic presentation. |
| `dart_eval` | Interpreter/compiler runtime used to compile and execute preview Dart source. |
| `flutter_eval` (Git) | Flutter widget bridge plugin used with `dart_eval`; pinned to a specific Git commit because the preview relies on this bridge implementation. |
| `encrypt` | Declared for encryption functionality, but no import/use is currently present in `lib/`; verify whether it is needed before removing it. |
| `archive` | Declared for archive/compression functionality, but no import/use is currently present in `lib/`; verify whether it is needed before removing it. |
| `crypto` | Declared for cryptographic primitives, but no import/use is currently present in `lib/`; verify whether it is needed before removing it. |

Several hosted dependencies (`get_it`, `encrypt`, `archive`, and `crypto`) do not
specify version constraints in the current manifest. The resolved versions are
recorded in `pubspec.lock`; adding explicit compatible constraints would make
the intended dependency range clearer for future updates.

### Development dependencies and Flutter configuration

- `flutter_test` (SDK) provides Flutter widget and unit test support.
- `flutter_lints` supplies the standard Flutter lint rules for development.
- `uses-material-design: true` enables the Material icon font used by the
  app’s `Icons.*` widgets.
- The commented `softconnect_utilities` Git dependency is inactive and does
  not participate in dependency resolution.

### Where to validate changes

From `omni_wire/`, run `flutter test` for tests and `flutter analyze` for static
analysis. The preview compiler and its entry-point behavior are covered by
`test/app_preview_compiler_service_test.dart`.
