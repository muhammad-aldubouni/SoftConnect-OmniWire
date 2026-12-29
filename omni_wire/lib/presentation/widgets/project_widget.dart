import 'package:omni_wire/core/enums/board.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:state_shell/material.dart';

class ProjectWidget extends StatelessWidget {
  const ProjectWidget({required this.vm, super.key});

  final IdeShellViewmodel vm;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: vm,
      builder: (context, _) => PopupMenuButton<_ProjectMenuAction>(
        tooltip: 'Project menu',
        offset: const Offset(0, 8),
        color: EnterpriseColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: EnterpriseColors.border),
        ),
        onSelected: (action) => unawaited(_handleAction(context, action)),
        itemBuilder: (context) => [
          _buildMenuItem(
            icon: Icons.add_box_outlined,
            label: 'New project',
            value: _ProjectMenuAction.create,
          ),
          _buildMenuItem(
            icon: Icons.folder_open_outlined,
            label: 'Open project',
            value: _ProjectMenuAction.open,
          ),
          const PopupMenuDivider(height: 8),
          _buildMenuItem(
            icon: Icons.save_outlined,
            label: 'Save project',
            value: _ProjectMenuAction.save,
            enabled: vm.currentProject != null,
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 38, maxWidth: 210),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: EnterpriseColors.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: EnterpriseColors.panel),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: EnterpriseColors.selected.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  Icons.folder_open_rounded,
                  size: 15,
                  color: EnterpriseColors.selected,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  vm.currentProject?.name ?? 'Project',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.jetBrainsMono(
                    color: EnterpriseColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: EnterpriseColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<_ProjectMenuAction> _buildMenuItem({
    required IconData icon,
    required String label,
    required _ProjectMenuAction value,
    bool enabled = true,
  }) {
    return PopupMenuItem<_ProjectMenuAction>(
      value: value,
      enabled: enabled,
      height: 38,
      child: Row(
        children: [
          Icon(icon, size: 17, color: EnterpriseColors.textMuted),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.jetBrainsMono(
              color: EnterpriseColors.textPrimary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    _ProjectMenuAction action,
  ) async {
    String? message;
    var succeeded = false;
    switch (action) {
      case _ProjectMenuAction.create:
        final project = await _showCreateProjectDialog(context);
        if (project == null || !context.mounted) return;
        final result = await vm.createProject(project.name, project.board);
        if (result.error) {
          message = result.errorMessage;
        } else if (result.data != null) {
          message = 'Created ${result.data!.name}';
          succeeded = true;
        }
      case _ProjectMenuAction.open:
        final result = await vm.loadProject();
        if (result.error) {
          message = result.errorMessage;
        } else if (result.data != null) {
          message = 'Opened ${result.data!.name}';
          succeeded = true;
        }
      case _ProjectMenuAction.save:
        final result = vm.saveProject();
        if (result.error) {
          message = result.errorMessage;
        } else if (result.data == true) {
          message = 'Saved ${vm.currentProject!.name}';
          succeeded = true;
        }
    }

    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: succeeded
                ? EnterpriseColors.green
                : Theme.of(context).colorScheme.error,
            content: Text(message),
          ),
        );
    }
  }

  Future<_NewProject?> _showCreateProjectDialog(BuildContext context) {
    return showDialog<_NewProject>(
      context: context,
      builder: (_) => const _CreateProjectDialog(),
    );
  }
}

class _CreateProjectDialog extends StatefulWidget {
  const _CreateProjectDialog();

  @override
  State<_CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<_CreateProjectDialog> {
  final TextEditingController _nameController = TextEditingController();
  String? _validationMessage;
  Board _board = Board.values.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                  fillColor: EnterpriseColors.bg,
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
                  for (final board in Board.values)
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

enum _ProjectMenuAction { create, open, save }

typedef _NewProject = ({String name, Board board});
