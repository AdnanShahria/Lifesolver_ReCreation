import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'client_config.dart';
import 'env.dart';
import 'theme.dart';

/// Compact debug/profile banner showing the active API target (`Local :8788`
/// or `Cloudflare Cloud`) and allowing instant runtime switching without
/// recompiling. Renders nothing in release builds.
class DebugServerBanner extends ConsumerWidget {
  const DebugServerBanner({super.key});

  String _shortHostLabel(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return url;
    if (url == Env.productionApiBaseUrl) return 'Cloudflare Cloud';
    if (uri.host == '10.0.2.2' ||
        uri.host == '127.0.0.1' ||
        uri.host == 'localhost') {
      return 'Local :${uri.hasPort ? uri.port : 8788}';
    }
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  Future<void> _openSwitcher(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CyberNoirTheme.boardCard,
      builder: (_) => const _DebugServerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kReleaseMode) {
      return const SizedBox.shrink();
    }

    final configAsync = ref.watch(clientConfigProvider);
    final config = configAsync.valueOrNull;
    final loaded = config?.loadedFromServer ?? false;
    final isLoading = configAsync.isLoading;
    final activeUrl = Env.apiBaseUrl;
    final label = _shortHostLabel(activeUrl);

    final statusColor = isLoading
        ? CyberNoirTheme.textMuted
        : (loaded ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.amberOrange);

    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: 'Switch dev API server. Current: $label',
        child: InkWell(
          onTap: () => _openSwitcher(context, ref),
          borderRadius: BorderRadius.circular(999),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: CyberNoirTheme.boardCard,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: CyberNoirTheme.boardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Env.isUsingProductionServer
                        ? LucideIcons.cloud
                        : LucideIcons.terminal,
                    size: 14,
                    color: CyberNoirTheme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    LucideIcons.chevronDown,
                    size: 14,
                    color: CyberNoirTheme.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DebugServerSheet extends ConsumerStatefulWidget {
  const _DebugServerSheet();

  @override
  ConsumerState<_DebugServerSheet> createState() => _DebugServerSheetState();
}

class _DebugServerSheetState extends ConsumerState<_DebugServerSheet> {
  final _customUrlController = TextEditingController();
  bool _switching = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final override = Env.debugApiBaseUrlOverride;
    if (override != null && override != Env.productionApiBaseUrl) {
      _customUrlController.text = override;
    }
  }

  @override
  void dispose() {
    _customUrlController.dispose();
    super.dispose();
  }

  Future<void> _selectServer(String? url) async {
    setState(() {
      _switching = true;
      _validationError = null;
    });
    try {
      await ref.read(clientConfigProvider.notifier).switchDebugServer(url);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _switching = false);
      }
    }
  }

  Future<void> _applyCustomUrl() async {
    final raw = _customUrlController.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() {
        _validationError = 'Enter a valid http:// or https:// URL.';
      });
      return;
    }
    await _selectServer(raw);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final config = ref.watch(clientConfigProvider).valueOrNull;
    const usbReverseUrl = 'http://127.0.0.1:8788';
    final activeUrl = Env.apiBaseUrl;
    final isLocalSelected = Env.debugApiBaseUrlOverride == null &&
        activeUrl == Env.localDevApiBaseUrl;
    final isUsbPhoneSelected = activeUrl == usbReverseUrl;
    final isProdSelected = activeUrl == Env.productionApiBaseUrl;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Debug API Target',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Active: $activeUrl',
                style: const TextStyle(
                  fontSize: 13,
                  color: CyberNoirTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(
                      (config?.loadedFromServer ?? false)
                          ? LucideIcons.checkCircle2
                          : LucideIcons.alertCircle,
                      size: 16,
                      color: (config?.loadedFromServer ?? false)
                          ? CyberNoirTheme.emeraldGreen
                          : CyberNoirTheme.amberOrange,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (config?.loadedFromServer ?? false)
                            ? 'Cloudflare config loaded • Google Auth: ${config!.google.enabled ? 'Ready' : 'Not set'}'
                            : 'Server unreachable — using offline fallback',
                        style: const TextStyle(
                          fontSize: 13,
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh server config',
                      onPressed: _switching
                          ? null
                          : () => ref.read(clientConfigProvider.notifier).refresh(),
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ServerOptionTile(
                icon: LucideIcons.smartphone,
                title: 'Local USB Phone (adb reverse)',
                subtitle: usbReverseUrl,
                selected: isUsbPhoneSelected,
                enabled: !_switching,
                onTap: () => _selectServer(usbReverseUrl),
              ),
              const SizedBox(height: 10),
              _ServerOptionTile(
                icon: LucideIcons.terminal,
                title: 'Local Android Emulator',
                subtitle: Env.localDevApiBaseUrl,
                selected: isLocalSelected && !isUsbPhoneSelected,
                enabled: !_switching,
                onTap: () => _selectServer(null),
              ),
              const SizedBox(height: 10),
              _ServerOptionTile(
                icon: LucideIcons.cloud,
                title: 'Cloudflare Production',
                subtitle: Env.productionApiBaseUrl,
                selected: isProdSelected,
                enabled: !_switching,
                onTap: () => _selectServer(Env.productionApiBaseUrl),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _customUrlController,
                enabled: !_switching,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'Custom Dev URL (optional)',
                  hintText: 'http://127.0.0.1:8788',
                  errorText: _validationError,
                  suffixIcon: TextButton(
                    onPressed: _switching ? null : _applyCustomUrl,
                    child: const Text('Apply'),
                  ),
                ),
                onSubmitted: (_) => _applyCustomUrl(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerOptionTile extends StatelessWidget {
  const _ServerOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? CyberNoirTheme.cyanSurface
              : CyberNoirTheme.boardInput,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? CyberNoirTheme.cyan500
                : CyberNoirTheme.boardSeparator,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected
                  ? CyberNoirTheme.cyan400
                  : CyberNoirTheme.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: CyberNoirTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                LucideIcons.check,
                size: 18,
                color: CyberNoirTheme.cyan400,
              ),
          ],
        ),
      ),
    );
  }
}
