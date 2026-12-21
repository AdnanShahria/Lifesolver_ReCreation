import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import '../services/mind_share_service.dart';
import 'mind_ui_library.dart';

/// Opens the unified Share Sheet for a Mind note/file or folder:
/// 1. Send an independent Snapshot Copy to another LifeSolver account (live
///    account lookup & verification by email or name).
/// 2. Share via Android native apps (WhatsApp, Telegram, Gmail, Drive, etc.).
Future<void> showMindShareSheet(
  BuildContext context, {
  NoteItem? note,
  NoteFolder? folder,
  List<NoteFolder> allFolders = const [],
  List<NoteItem> allNotes = const [],
}) {
  assert(note != null || folder != null);
  return showMindModalSheet<void>(
    context,
    builder: (sheetCtx) => _MindShareSheetBody(
      note: note,
      folder: folder,
      allFolders: allFolders,
      allNotes: allNotes,
    ),
  );
}

class _MindShareSheetBody extends ConsumerStatefulWidget {
  const _MindShareSheetBody({
    this.note,
    this.folder,
    this.allFolders = const [],
    this.allNotes = const [],
  });

  final NoteItem? note;
  final NoteFolder? folder;
  final List<NoteFolder> allFolders;
  final List<NoteItem> allNotes;

  @override
  ConsumerState<_MindShareSheetBody> createState() =>
      _MindShareSheetBodyState();
}

class _MindShareSheetBodyState extends ConsumerState<_MindShareSheetBody> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  bool _isSearching = false;
  bool _hasSearched = false;
  bool _isSending = false;
  String? _sendingUserId;
  String? _errorMsg;
  List<Map<String, dynamic>> _results = const [];

  bool get _isFolder => widget.folder != null;
  String get _targetTitle => _isFolder
      ? widget.folder!.name
      : (widget.note!.title.trim().isEmpty
          ? 'Untitled Note'
          : widget.note!.title.trim());

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = const [];
        _hasSearched = false;
        _isSearching = false;
        _errorMsg = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _errorMsg = null;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _performLookup(trimmed);
    });
  }

  Future<void> _performLookup(String query) async {
    try {
      final matches =
          await ref.read(mindApiServiceProvider).lookupShareUsers(query);
      if (!mounted) return;
      setState(() {
        _results = matches;
        _hasSearched = true;
        _isSearching = false;
        _errorMsg = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _hasSearched = true;
        _results = const [];
        _errorMsg = 'Could not verify account right now: $e';
      });
    }
  }

  Future<void> _sendSnapshotTo(Map<String, dynamic> user) async {
    final recipientId = user['id']?.toString() ?? '';
    final recipientName = user['name']?.toString() ?? 'User';
    if (recipientId.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
      _sendingUserId = recipientId;
      _errorMsg = null;
    });

    try {
      final api = ref.read(mindApiServiceProvider);
      final Map<String, dynamic> res;
      if (_isFolder) {
        res = await api.shareFolderSnapshot(
          folderId: widget.folder!.id,
          recipientUserId: recipientId,
        );
      } else {
        res = await api.shareNoteSnapshot(
          noteId: widget.note!.id,
          recipientUserId: recipientId,
        );
      }
      if (!mounted) return;

      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();

      final summary = _isFolder
          ? 'Sent independent folder snapshot to $recipientName '
              '(${res['clonedNotes'] ?? 0} notes, ${res['clonedFolders'] ?? 1} folders).'
          : 'Sent independent snapshot copy to $recipientName. Future edits stay separate.';

      messenger?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(summary),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _sendingUserId = null;
        _errorMsg = 'Failed to send snapshot: $e';
      });
    }
  }

  Future<void> _shareViaAndroidApps() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    bool ok;
    if (_isFolder) {
      ok = await MindShareService.shareFolder(
        folder: widget.folder!,
        allFolders: widget.allFolders,
        allNotes: widget.allNotes,
      );
    } else {
      ok = await MindShareService.shareNote(widget.note!);
    }
    if (!ok) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not open Android share sheet on this device.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final isDark = c.isDark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E121B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: c.glassCardBorder),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.separator,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.cyan.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _isFolder ? LucideIcons.folderSymlink : LucideIcons.share2,
                    size: 18,
                    color: c.cyan,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isFolder ? 'Share Folder' : 'Share File / Note',
                        style: FinanceTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        _targetTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Section 1: LifeSolver Account Snapshot Share ──
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF4F7FB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.userCheck, size: 14, color: c.emerald),
                      const SizedBox(width: 6),
                      Text(
                        'Send to LifeSolver Account (Snapshot Copy)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Creates a separate independent copy in their account. '
                    'Any edits you make after sharing will NOT affect their copy.',
                    style: TextStyle(
                      fontSize: 11.2,
                      color: c.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: _onQueryChanged,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search by email or name to verify...',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: c.textTertiary,
                      ),
                      suffixIcon: _isSearching
                          ? Padding(
                              padding: const EdgeInsets.all(12),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.accent,
                                ),
                              ),
                            )
                          : (_searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    LucideIcons.x,
                                    size: 15,
                                    color: c.textTertiary,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _onQueryChanged('');
                                  },
                                )
                              : null),
                      isDense: true,
                    ),
                  ),
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorMsg!,
                      style: TextStyle(fontSize: 11.5, color: c.rose),
                    ),
                  ],
                  if (_hasSearched && !_isSearching && _results.isEmpty && _errorMsg == null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(LucideIcons.circleX, size: 15, color: c.rose),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'No LifeSolver account found for "${_searchCtrl.text.trim()}"',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.rose,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_results.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final user in _results)
                      _buildUserRow(c, isDark, user),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),
            // ── Section 2: Native Android Share Sheet ──
            OutlinedButton.icon(
              onPressed: _isSending ? null : _shareViaAndroidApps,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                side: BorderSide(color: c.borderButton),
              ),
              icon: Icon(LucideIcons.externalLink, size: 16, color: c.textPrimary),
              label: Text(
                'Share via Android Apps (WhatsApp, Gmail, Drive...)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserRow(
    FinanceColors c,
    bool isDark,
    Map<String, dynamic> user,
  ) {
    final id = user['id']?.toString() ?? '';
    final name = user['name']?.toString() ?? 'User';
    final email = user['email']?.toString() ?? '';
    final isExact = user['exactEmailMatch'] == true;
    final isVerified = user['isVerified'] == true;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    final busy = _isSending && _sendingUserId == id;

    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isExact
              ? c.emerald.withValues(alpha: 0.55)
              : c.separator,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: c.accentSoft,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: c.accent,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 4),
                      Icon(
                        LucideIcons.badgeCheck,
                        size: 13.5,
                        color: c.emerald,
                      ),
                    ],
                  ],
                ),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _isSending ? null : () => _sendSnapshotTo(user),
            style: FilledButton.styleFrom(
              backgroundColor: c.emerald,
              foregroundColor: const Color(0xFF062016),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              minimumSize: const Size(0, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: busy
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF062016),
                    ),
                  )
                : const Text(
                    'Send Copy',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
    );
  }
}
