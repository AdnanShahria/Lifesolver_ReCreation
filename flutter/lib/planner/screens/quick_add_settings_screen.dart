import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/quick_add_option.dart';
import '../providers/quick_add_options_provider.dart';
import '../widgets/planner_ui_helpers.dart';

/// Quick Add toolbar & template customization screen styled with the Finance Design System.
class QuickAddSettingsScreen extends ConsumerWidget {
  const QuickAddSettingsScreen({super.key});

  String _optionSubtitle(QuickAddOptionId option) {
    switch (option) {
      case QuickAddOptionId.date:
        return 'Due date presets & calendar picker (Always active)';
      case QuickAddOptionId.priority:
        return 'Flag priority anchored above bar (keeps keyboard open)';
      case QuickAddOptionId.tag:
        return 'Attach #tags & create new labels';
      case QuickAddOptionId.list:
        return 'Assign task to Inbox or custom list';
      case QuickAddOptionId.image:
        return 'Pick from Gallery, Camera, or paste image URL';
      case QuickAddOptionId.template:
        return 'Apply built-in or custom task templates';
      case QuickAddOptionId.convertNote:
        return 'Switch between actionable Task and Note';
      case QuickAddOptionId.fullScreen:
        return 'Expand into full-screen task editor';
      case QuickAddOptionId.time:
        return 'Schedule exact due time';
      case QuickAddOptionId.repeat:
        return 'Daily, weekdays, weekly, monthly, or yearly';
      case QuickAddOptionId.subtask:
        return 'Add checklist subtasks inline';
      case QuickAddOptionId.voice:
        return 'Live voice dictation directly into task';
    }
  }

  Future<void> _openCreateTemplateSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final created = await FinanceModalSheet.show<QuickAddTemplateItem>(
      context,
      builder: (_) => const _CreateTemplateModal(),
    );
    if (created != null) {
      await ref
          .read(quickAddOptionsProvider.notifier)
          .addCustomTemplate(created);
      if (context.mounted) {
        showPlannerInfoSnackBar(
          context,
          'Added template "${created.name}"',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final financeTheme = FinanceTheme.build(
      themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light,
    );
    final optionsState = ref.watch(quickAddOptionsProvider);
    final notifier = ref.read(quickAddOptionsProvider.notifier);

    return Theme(
      data: financeTheme,
      child: Builder(
        builder: (themedCtx) {
          final c = FinanceColors.of(themedCtx);
          return Scaffold(
            backgroundColor: c.canvasBg,
            appBar: AppBar(
              backgroundColor: c.canvasBg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leadingWidth: 52,
              leading: Semantics(
                button: true,
                label: 'Back',
                child: IconButton(
                  onPressed: () => Navigator.of(themedCtx).pop(),
                  icon: Icon(
                    LucideIcons.arrowLeft,
                    size: 20,
                    color: c.textPrimary,
                  ),
                  tooltip: 'Back',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                ),
              ),
              titleSpacing: 4,
              title: Text(
                'Settings',
                style: FinanceTypography.display(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              actions: [
                TextButton.icon(
                  onPressed: () => _openCreateTemplateSheet(themedCtx, ref),
                  icon: Icon(LucideIcons.plus, size: 15, color: c.accent),
                  label: Text(
                    'Add',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Reset Quick Add options to defaults',
                  child: TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      notifier.resetDefaults();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: c.textSecondary,
                      minimumSize: const Size(48, 44),
                    ),
                    child: const Text(
                      'Reset',
                      style:
                          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 36),
                children: [
                  _LivePreviewCard(
                    activeOptions: optionsState.activeOptions,
                    c: c,
                  ),
                  const SizedBox(height: 20),

                  // ── Active Toolbar Options ──
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Row(
                      children: [
                        Text(
                          'Edit Options',
                          style: FinanceTypography.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${optionsState.activeOptions.length} active',
                          style: FinanceTypography.mono(
                            fontSize: 11.5,
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _OptionsReorderCard(
                    options: optionsState.activeOptions,
                    isActiveList: true,
                    c: c,
                    subtitleFor: _optionSubtitle,
                    onToggleOption: (option) {
                      HapticFeedback.selectionClick();
                      notifier.moveToMore(option);
                    },
                    onReorder: notifier.reorderActive,
                  ),
                  const SizedBox(height: 18),

                  // ── More Divider ──
                  Row(
                    children: [
                      Expanded(child: Divider(color: c.separator, height: 1)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          'More',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: c.separator, height: 1)),
                    ],
                  ),
                  const SizedBox(height: 14),

                  _OptionsReorderCard(
                    options: optionsState.moreOptions,
                    isActiveList: false,
                    c: c,
                    subtitleFor: _optionSubtitle,
                    emptyText:
                        'All Quick Add tools are currently in your toolbar.',
                    onToggleOption: (option) {
                      HapticFeedback.selectionClick();
                      notifier.moveToActive(option);
                    },
                    onReorder: notifier.reorderMore,
                  ),
                  const SizedBox(height: 24),

                  // ── Custom Templates Section (Add New Presets) ──
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Custom Quick Templates',
                              style: FinanceTypography.display(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Create reusable presets for the Template tool.',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      BoardButton(
                        label: 'New Template',
                        leadingIcon: LucideIcons.plus,
                        variant: 'primary',
                        height: 36,
                        onPressed: () =>
                            _openCreateTemplateSheet(themedCtx, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FinanceGlassCard(
                    borderRadius: 16,
                    padding: EdgeInsets.zero,
                    child: optionsState.customTemplates.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 18,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: c.accentSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    LucideIcons.layoutTemplate,
                                    size: 17,
                                    color: c.accent,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'No custom templates yet. Tap "New Template" or "+ Add" above to create one.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            children: [
                              for (var i = 0;
                                  i < optionsState.customTemplates.length;
                                  i++) ...[
                                Builder(
                                  builder: (_) {
                                    final tpl = optionsState.customTemplates[i];
                                    return ListTile(
                                      leading: Icon(
                                        LucideIcons.layoutTemplate,
                                        size: 18,
                                        color:
                                            tickTickPriorityColor(tpl.priority),
                                      ),
                                      title: Text(
                                        tpl.name,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      subtitle: Text(
                                        [
                                          if (tpl.title.isNotEmpty) tpl.title,
                                          if (tpl.tags.isNotEmpty)
                                            tpl.tags
                                                .map((t) => '#$t')
                                                .join(' '),
                                          if (tpl.subtasks.isNotEmpty)
                                            '${tpl.subtasks.length} subtasks',
                                        ].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        icon: Icon(
                                          LucideIcons.trash2,
                                          size: 16,
                                          color: c.rose,
                                        ),
                                        tooltip: 'Delete template',
                                        onPressed: () {
                                          HapticFeedback.selectionClick();
                                          notifier.removeCustomTemplate(tpl.id);
                                        },
                                      ),
                                    );
                                  },
                                ),
                                if (i < optionsState.customTemplates.length - 1)
                                  Divider(
                                    height: 1,
                                    indent: 52,
                                    color: c.separator,
                                  ),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LivePreviewCard extends StatelessWidget {
  const _LivePreviewCard({
    required this.activeOptions,
    required this.c,
  });

  final List<QuickAddOptionId> activeOptions;
  final FinanceColors c;

  @override
  Widget build(BuildContext context) {
    return FinanceGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'LIVE TOOLBAR PREVIEW',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'What would you like to do?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final option in activeOptions) ...[
                        Padding(
                          padding: const EdgeInsets.only(right: 14),
                          child: Icon(
                            option.icon,
                            size: 19,
                            color: option == QuickAddOptionId.date
                                ? c.accent
                                : c.textSecondary,
                          ),
                        ),
                      ],
                      Icon(
                        LucideIcons.ellipsis,
                        size: 19,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.accent, c.accentHover],
                  ),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.sendHorizontal,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionsReorderCard extends StatelessWidget {
  const _OptionsReorderCard({
    required this.options,
    required this.isActiveList,
    required this.c,
    required this.subtitleFor,
    required this.onToggleOption,
    required this.onReorder,
    this.emptyText,
  });

  final List<QuickAddOptionId> options;
  final bool isActiveList;
  final FinanceColors c;
  final String Function(QuickAddOptionId) subtitleFor;
  final ValueChanged<QuickAddOptionId> onToggleOption;
  final void Function(int oldIndex, int newIndex) onReorder;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return FinanceGlassCard(
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Center(
          child: Text(
            emptyText ?? 'No options here',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: c.textTertiary,
            ),
          ),
        ),
      );
    }

    return FinanceGlassCard(
      borderRadius: 16,
      padding: EdgeInsets.zero,
      child: ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (oldIndex, newIndex) => onReorder(
          oldIndex,
          oldIndex < newIndex ? newIndex + 1 : newIndex,
        ),
        proxyDecorator: (child, index, animation) {
          return Material(
            color: c.bgPrimary,
            elevation: 6,
            borderRadius: BorderRadius.circular(14),
            child: child,
          );
        },
        itemCount: options.length,
        itemBuilder: (context, index) {
          final option = options[index];
          final isLocked = isActiveList && option.isLocked;
          final circleColor = isLocked
              ? c.textTertiary.withValues(alpha: 0.45)
              : isActiveList
                  ? c.rose
                  : c.emerald;

          return Column(
            key: ValueKey('quick_add_opt_${option.storageKey}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Semantics(
                        container: true,
                        button: !isLocked,
                        label: isLocked
                            ? '${option.label} is always enabled'
                            : isActiveList
                                ? 'Remove ${option.label} from toolbar'
                                : 'Add ${option.label} to toolbar',
                        child: InkWell(
                          key: ValueKey('quick_add_toggle_${option.storageKey}'),
                          onTap: isLocked ? null : () => onToggleOption(option),
                          borderRadius: BorderRadius.circular(22),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: circleColor,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  isActiveList
                                      ? LucideIcons.minus
                                      : LucideIcons.plus,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: c.separator),
                        ),
                        child: Icon(
                          option.icon,
                          size: 16,
                          color: isActiveList ? c.accent : c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              option.label,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              subtitleFor(option),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Semantics(
                          label: 'Reorder ${option.label}',
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Icon(
                                LucideIcons.gripVertical,
                                size: 18,
                                color: c.textTertiary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < options.length - 1)
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 16,
                  color: c.separator,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CreateTemplateModal extends StatefulWidget {
  const _CreateTemplateModal();

  @override
  State<_CreateTemplateModal> createState() => _CreateTemplateModalState();
}

class _CreateTemplateModalState extends State<_CreateTemplateModal> {
  final _nameCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _subtasksCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  PriorityLevel _priority = PriorityLevel.medium;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _tagsCtrl.dispose();
    _subtasksCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a template name.');
      return;
    }
    final tags = _tagsCtrl.text
        .split(',')
        .map((s) => s.trim().replaceFirst('#', ''))
        .where((s) => s.isNotEmpty)
        .toList();
    final subtasks = _subtasksCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    Navigator.of(context).pop(
      QuickAddTemplateItem(
        id: 'tpl_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        title: _titleCtrl.text.trim(),
        priority: _priority,
        tags: tags,
        notes: _notesCtrl.text.trim(),
        subtasks: subtasks,
        isCustom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'New Quick Add Template',
      footer: Row(
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BoardButton(
              label: 'Save Template',
              leadingIcon: LucideIcons.check,
              variant: 'primary',
              onPressed: _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Template Name'),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'e.g. Daily Standup, Invoice Check',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Default Task Title (optional)'),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              hintText: 'e.g. Standup: ',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Priority'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in [
                PriorityLevel.urgent,
                PriorityLevel.high,
                PriorityLevel.medium,
                PriorityLevel.low,
                PriorityLevel.none,
              ])
                ChoiceChip(
                  selected: _priority == p,
                  label: Text(p.label),
                  avatar: Icon(
                    LucideIcons.flag,
                    size: 13,
                    color: tickTickPriorityColor(p),
                  ),
                  selectedColor: c.accentSoft,
                  onSelected: (_) => setState(() => _priority = p),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const FieldLabel('Tags (comma separated)'),
          TextField(
            controller: _tagsCtrl,
            decoration: const InputDecoration(
              hintText: 'work, sprint, morning',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Checklist Subtasks (one per line)'),
          TextField(
            controller: _subtasksCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Check blockers\nUpdate board',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Notes'),
          TextField(
            controller: _notesCtrl,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Optional default notes...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontSize: 12.5, color: c.rose),
            ),
          ],
        ],
      ),
    );
  }
}
