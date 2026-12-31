import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/app_language_provider.dart';
import '../_core/debug_server_banner.dart';
import '../_core/offline/offline_store.dart';
import '../_core/offline/sync_engine.dart';
import '../_core/ota_updater.dart';
import '../_core/tutorial/tutorial_models.dart';
import '../_core/tutorial/tutorial_overlay.dart';
import '../_core/tutorial/tutorial_provider.dart';
import '../finance/providers/finance_providers.dart';
import '../finance/theme/finance_theme.dart';
import '../auth/models/app_user.dart';
import '../auth/providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoggingOut = false;
  bool _checkingUpdate = false;
  bool _clearingCache = false;
  int _cacheSizeBytes = 0;
  String _appVersionLabel = OtaUpdater.fallbackVersion;

  @override
  void initState() {
    super.initState();
    OtaUpdater.getInstalledInfo().then((info) {
      if (mounted) {
        setState(() => _appVersionLabel = info.displayLabel);
      }
    });
    _refreshCacheSize();
  }

  Future<void> _refreshCacheSize() async {
    final bytes = await OfflineStore.estimateCacheSizeBytes();
    if (mounted) {
      setState(() => _cacheSizeBytes = bytes);
    }
  }

  Future<void> _handleClearReadCache() async {
    if (_clearingCache) return;
    setState(() => _clearingCache = true);
    try {
      await OfflineStore.clearReadCacheOnly();
      await _refreshCacheSize();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Offline read cache cleared. Pending edits were preserved.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _clearingCache = false);
    }
  }

  Future<void> _handleCheckUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      await OtaUpdater.checkForUpdate(context, manual: true);
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _confirmLogout() async {
    final c = FinanceColors.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: c.bgPrimary,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.borderButton,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Log out of LifeSolver?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your encrypted session token will be cleared from this device.',
                  style: TextStyle(
                    fontSize: 14,
                    color: c.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.rose,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    child: const Text('Log out'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isLoggingOut = true);
    try {
      await ref.read(authProvider.notifier).logout();
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final authAsync = ref.watch(authProvider);
    final user = authAsync.valueOrNull?.user;
    final themeMode = ref.watch(financeThemeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final lang = ref.watch(appLanguageProvider);

    return Scaffold(
      backgroundColor: c.canvasBg,
      appBar: AppBar(
        title: Text(trLang(lang, en: 'Account & Profile', bn: 'অ্যাকাউন্ট ও প্রোফাইল')),
        actions: [
          IconButton(
            tooltip: trLang(lang, en: 'Tutorial & Guide', bn: 'গাইড'),
            onPressed: () => showModuleTutorialSheet(
              context,
              ref,
              preferredModule: TutorialModule.profile,
            ),
            icon: const Icon(LucideIcons.circleHelp, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
          physics: const BouncingScrollPhysics(),
          children: [
            _ProfileHeaderCard(user: user),
            const SizedBox(height: 16),
            if (user != null && !user.isVerified) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.amberSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: c.amber.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.alertCircle,
                      size: 20,
                      color: c.amber,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Email verification pending',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Verify your email address to enable full account recovery.',
                            style: TextStyle(
                              fontSize: 14,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => context.go(
                        '/verify-otp?email=${Uri.encodeComponent(user.email)}&purpose=verification',
                      ),
                      child: const Text('Verify'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.bgPrimary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.borderButton),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trLang(lang, en: 'Preferences & Help', bn: 'পছন্দ ও সহায়তা'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    key: TutorialTargets.profileTheme,
                    children: [
                      Icon(
                        isDark ? LucideIcons.moon : LucideIcons.sun,
                        size: 18,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          trLang(lang, en: 'Theme', bn: 'থিম'),
                          style: TextStyle(fontSize: 14, color: c.textSecondary),
                        ),
                      ),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text(trLang(lang, en: 'Light', bn: 'লাইট')),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text(trLang(lang, en: 'Dark', bn: 'ডার্ক')),
                          ),
                        ],
                        selected: {isDark ? ThemeMode.dark : ThemeMode.light},
                        onSelectionChanged: (sel) {
                          if (sel.isNotEmpty) {
                            ref
                                .read(financeThemeModeProvider.notifier)
                                .setMode(sel.first);
                          }
                        },
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  Row(
                    key: TutorialTargets.profileLanguage,
                    children: [
                      Icon(
                        LucideIcons.languages,
                        size: 18,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          trLang(lang, en: 'Language', bn: 'ভাষা'),
                          style: TextStyle(fontSize: 14, color: c.textSecondary),
                        ),
                      ),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        segments: const [
                          ButtonSegment(value: 'en', label: Text('English')),
                          ButtonSegment(value: 'bn', label: Text('বাংলা')),
                        ],
                        selected: {lang},
                        onSelectionChanged: (sel) {
                          if (sel.isNotEmpty) {
                            ref
                                .read(appLanguageProvider.notifier)
                                .setLanguage(sel.first);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    key: TutorialTargets.profileUpdates,
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref.read(appTutorialProvider.notifier).startFullTour();
                      },
                      icon: const Icon(LucideIcons.bookOpen, size: 16),
                      label: Text(
                        trLang(
                          lang,
                          en: 'Replay App Tutorial',
                          bn: 'অ্যাপ টিউটোরিয়াল আবার দেখুন',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.bgPrimary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.borderButton),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trLang(lang, en: 'Workspace details', bn: 'ওয়ার্কস্পেস তথ্য'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _InfoRow(
                    icon: LucideIcons.shield,
                    label: 'Session storage',
                    value: 'Encrypted device storage',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  const _InfoRow(
                    icon: LucideIcons.refreshCw,
                    label: 'Data sync',
                    value: 'Auto-sync enabled',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _InfoRow(
                    icon: LucideIcons.info,
                    label: 'App version',
                    value: _appVersionLabel,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _checkingUpdate ? null : _handleCheckUpdates,
                      icon: _checkingUpdate
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.download, size: 16),
                      label: Text(
                        _checkingUpdate ? 'Checking for updates...' : 'Check for updates',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _OfflineSyncCard(
              cacheSizeBytes: _cacheSizeBytes,
              clearingCache: _clearingCache,
              onClearReadCache: _handleClearReadCache,
            ),
            const SizedBox(height: 24),
            if (!kReleaseMode) ...[
              const DebugServerBanner(),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isLoggingOut ? null : _confirmLogout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.rose,
                  side: BorderSide(
                    color: c.rose.withValues(alpha: 0.45),
                  ),
                ),
                icon: _isLoggingOut
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.rose,
                        ),
                      )
                    : const Icon(LucideIcons.logOut, size: 18),
                label: Text(_isLoggingOut ? 'Logging out...' : 'Log out'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({required this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final displayName = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : 'LifeSolver Member';
    final displayEmail = user?.email ?? 'Signed in';
    final isVerified = user?.isVerified ?? false;
    final avatarUrl = user?.avatarUrl;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.bgPrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.borderButton),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: c.accentSoft,
              shape: BoxShape.circle,
              border: Border.all(color: c.accent.withValues(alpha: 0.3)),
            ),
            clipBehavior: Clip.antiAlias,
            child: avatarUrl != null &&
                    Uri.tryParse(avatarUrl)?.scheme.toLowerCase() == 'https'
                ? Image.network(
                    avatarUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _InitialsAvatar(
                      initials: user?.initials ?? '?',
                    ),
                  )
                : _InitialsAvatar(initials: user?.initials ?? '?'),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayEmail,
                  style: TextStyle(
                    fontSize: 14,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isVerified
                        ? c.emeraldSoft
                        : c.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (isVerified
                              ? c.emerald
                              : c.amber)
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isVerified
                            ? LucideIcons.shieldCheck
                            : LucideIcons.clock,
                        size: 14,
                        color: isVerified
                            ? c.emerald
                            : c.amber,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isVerified ? 'Verified account' : 'Unverified email',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isVerified
                              ? c.emerald
                              : c.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: c.textPrimary,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: c.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: c.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _OfflineSyncCard extends ConsumerWidget {
  const _OfflineSyncCard({
    required this.cacheSizeBytes,
    required this.clearingCache,
    required this.onClearReadCache,
  });

  final int cacheSizeBytes;
  final bool clearingCache;
  final VoidCallback onClearReadCache;

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final sync = ref.watch(syncEngineProvider);
    final statusLabel = sync.isOffline
        ? 'Offline Mode'
        : sync.isSyncing
            ? 'Syncing...'
            : 'Online';
    final statusColor = sync.isOffline
        ? c.amber
        : c.emerald;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.bgPrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.borderButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Offline-First & Batched Sync',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _InfoRow(
            icon: LucideIcons.layers,
            label: 'Queued offline edits',
            value: sync.pendingCount == 0
                ? 'All synced'
                : '${sync.pendingCount} pending',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(),
          ),
          _InfoRow(
            icon: LucideIcons.clock,
            label: 'Sync schedule',
            value: 'Syncs automatically when online',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(),
          ),
          _InfoRow(
            icon: LucideIcons.hardDrive,
            label: 'Offline disk cache',
            value: _formatBytes(cacheSizeBytes),
          ),
          if (sync.lastError != null) ...[
            const SizedBox(height: 10),
            Text(
              sync.lastError!,
              style: TextStyle(
                fontSize: 12,
                color: c.amber,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: sync.isSyncing || sync.pendingCount == 0
                      ? null
                      : () => SyncEngine.instance.flushBatch(),
                  icon: sync.isSyncing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.refreshCw, size: 15),
                  label: Text(
                    sync.isSyncing ? 'Syncing...' : 'Sync Now',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: clearingCache ? null : onClearReadCache,
                  icon: const Icon(LucideIcons.trash2, size: 15),
                  label: Text(clearingCache ? 'Clearing...' : 'Clear Cache'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
