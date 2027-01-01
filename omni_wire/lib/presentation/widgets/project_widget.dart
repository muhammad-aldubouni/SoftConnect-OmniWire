import 'package:omni_wire/domain/entities/board.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:state_shell/material.dart';

class ProjectWidget extends StatelessWidget {
  const ProjectWidget({required this.vm, super.key});

  final IdeShellViewmodel vm;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: vm,
      // The app's own button and menu, so it looks and lights up like the rest.
      builder: (context, _) => MenuAnchor(
        alignmentOffset: const Offset(0, 8),
        menuChildren: [
          _item(context, Icons.add_box_outlined, 'New project', .create),
          _item(context, Icons.folder_open_outlined, 'Open project', .open),
          const Divider(height: 8),
          _item(
            context,
            Icons.save_outlined,
            'Save project',
            .save,
            enabled: vm.currentProject != null,
          ),
        ],
        builder: (context, menu, _) => Tooltip(
          message: 'Project menu',
          child: OutlinedButton(
            onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                const Icon(Icons.folder_open_outlined, size: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Text(
                    vm.currentProject?.name ?? 'Project',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String label,
    ProjectMenuAction action, {
    bool enabled = true,
  }) => MenuItemButton(
    leadingIcon: Icon(icon, size: 18),
    onPressed: enabled
        ? () => unawaited(runProjectAction(context, vm, action))
        : null,
    child: Text(label),
  );
}

/// Creates, opens or saves a project and reports how it went.
Future<void> runProjectAction(
  BuildContext context,
  IdeShellViewmodel vm,
  ProjectMenuAction action,
) async {
  // Looked up only once there is something to report.
  late final NotificationsViewmodel notices = serviceContainer.get();
  switch (action) {
    case ProjectMenuAction.create:
      final project = await showDialog<_NewProject>(
        context: context,
        builder: (_) => _CreateProjectDialog(vm.boards),
      );
      if (project == null) return;
      final result = await vm.createProject(project.name, project.board);
      if (result.error) {
        notices.error(result.errorMessage);
      } else if (result.data != null) {
        notices.success('Created ${result.data!.name}');
        _leaveStartScreen(vm);
      }
    case ProjectMenuAction.open:
      final result = await vm.loadProject();
      if (result.error) {
        notices.error(result.errorMessage);
      } else if (result.data != null) {
        notices.success('Opened ${result.data!.name}');
        _leaveStartScreen(vm);
      }
    case ProjectMenuAction.save:
      final result = vm.saveProject();
      if (result.error) {
        notices.error(result.errorMessage);
      } else {
        notices.success('Saved ${vm.currentProject!.name}');
      }
  }
}

void _leaveStartScreen(IdeShellViewmodel vm) {
  if (!vm.tabsState.data.contains(true)) vm.viewEmbeddedCodeBuilder();
}

class _CreateProjectDialog extends StatefulWidget {
  const _CreateProjectDialog(this.boards);

  final List<Board> boards;

  @override
  State<_CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<_CreateProjectDialog> {
  final TextEditingController _nameController = TextEditingController();
  String? _validationMessage;
  late Board _board = widget.boards.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: AlertDialog(
        backgroundColor: EnterpriseColors.surface,
        title: Text(
          'Create project',
          style: GoogleFonts.jetBrainsMono(
            color: EnterpriseColors.textBright,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                style: GoogleFonts.jetBrainsMono(
                  color: EnterpriseColors.textPrimary,
                  fontSize: 12,
                ),
                decoration: InputDecoration(
                  labelText: 'Project name',
                  hintText: 'my-project',
                  labelStyle: TextStyle(color: EnterpriseColors.textMuted),
                  hintStyle: TextStyle(color: EnterpriseColors.textMuted),
                  filled: true,
                  fillColor: EnterpriseColors.field,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: EnterpriseColors.panel),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: EnterpriseColors.panel),
                  ),
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Board>(
                initialValue: _board,
                dropdownColor: EnterpriseColors.surface,
                style: GoogleFonts.jetBrainsMono(
                  color: EnterpriseColors.textPrimary,
                  fontSize: 12,
                ),
                decoration: InputDecoration(
                  labelText: 'Board',
                  labelStyle: TextStyle(color: EnterpriseColors.textMuted),
                ),
                items: [
                  for (final board in widget.boards)
                    DropdownMenuItem(value: board, child: Text(board.label)),
                ],
                onChanged: (board) => _board = board ?? _board,
              ),
              if (_validationMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _validationMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _cancel, child: const Text('Cancel')),
          FilledButton(onPressed: _submit, child: const Text('Continue')),
        ],
      ),
    );
  }

  void _cancel() {
    Navigator.of(context).pop();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _validationMessage = 'Enter a project name.';
      });
      return;
    }
    Navigator.of(context).pop((name: name, board: _board));
  }
}

enum ProjectMenuAction { create, open, save }

typedef _NewProject = ({String name, Board board});
