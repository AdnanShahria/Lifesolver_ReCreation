import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../widgets/planner_ui_helpers.dart';

/// Finance-styled modal bottom sheet for creating a new custom Planner [TaskList].
class CreateListSheet extends ConsumerStatefulWidget {
  const CreateListSheet({super.key, this.initialFolderId});

  final String? initialFolderId;

  static Future<TaskList?> show(
    BuildContext context, {
    String? initialFolderId,
  }) {
    return FinanceModalSheet.show<TaskList>(
      context,
      builder: (_) => CreateListSheet(initialFolderId: initialFolderId),
    );
  }

  @override
  ConsumerState<CreateListSheet> createState() => _CreateListSheetState();
}

class _CreateListSheetState extends ConsumerState<CreateListSheet> {
  final _nameController = TextEditingController();
  String _selectedColor = kPlannerListColorPalette.first;
  String? _selectedFolderId;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.initialFolderId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter a list name.');
      return;
    }
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final created = await ref.read(plannerListsProvider.notifier).createList(
            name: name,
            color: _selectedColor,
            folderId: _selectedFolderId,
          );
      if (!mounted) return;
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(created);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = formatPlannerErrorMessage(
          err,
          fallback: 'Could not create list.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final folders =
        ref.watch(plannerListsProvider).valueOrNull?.folders ?? const <TaskFolder>[];

    return FinanceModalSheet(
      title: 'New List',
      titleLeading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: parseHexColor(_selectedColor).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: parseHexColor(_selectedColor).withValues(alpha: 0.4),
          ),
        ),
        child: Icon(
          LucideIcons.listTodo,
          size: 15,
          color: parseHexColor(_selectedColor),
        ),
      ),
      footer: Row(
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BoardButton(
              label: 'Create list',
              leadingIcon: LucideIcons.plus,
              loading: _isSubmitting,
              onPressed: _isSubmitting ? null : _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('List Name'),
          TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => _submit(),
            style: TextStyle(fontSize: 15, color: c.textPrimary),
            decoration: const InputDecoration(
              hintText: 'e.g. Product Sprint, Shopping',
            ),
          ),
          if (folders.isNotEmpty) ...[
            const SizedBox(height: 14),
            const FieldLabel('Folder (Optional)'),
            DropdownButtonFormField<String?>(
              initialValue: _selectedFolderId,
              isExpanded: true,
              dropdownColor: c.bgPrimary,
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No folder'),
                ),
                ...folders.map(
                  (f) => DropdownMenuItem<String?>(
                    value: f.id,
                    child: Text(f.name),
                  ),
                ),
              ],
              onChanged: _isSubmitting
                  ? null
                  : (val) => setState(() => _selectedFolderId = val),
            ),
          ],
          const SizedBox(height: 14),
          const FieldLabel('Color'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kPlannerListColorPalette.map((hex) {
              final color = parseHexColor(hex);
              final isSelected =
                  _selectedColor.toUpperCase() == hex.toUpperCase();
              return Semantics(
                button: true,
                selected: isSelected,
                label: 'List color $hex',
                child: TdPressable(
                  onTap: _isSubmitting
                      ? null
                      : () => setState(() => _selectedColor = hex),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(
                                  color: c.textPrimary,
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(
                                LucideIcons.check,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.rose.withValues(alpha: 0.4)),
              ),
              child: Text(
                _errorText!,
                style: TextStyle(fontSize: 13, color: c.textPrimary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
