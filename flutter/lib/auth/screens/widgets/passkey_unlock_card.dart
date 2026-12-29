import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../_core/theme.dart';

/// Compact companion actions shown below GoogleAuthButton on LoginScreen:
///  - Device Passkey / Biometric quick-unlock (when supported on device)
///  - Continue Offline · Local Mode (works with zero remote database)
class PasskeyUnlockCard extends StatelessWidget {
  const PasskeyUnlockCard({
    super.key,
    required this.showPasskeyButton,
    required this.isPasskeyLoading,
    required this.disabled,
    required this.onPasskeyPressed,
    required this.onOfflinePressed,
  });

  final bool showPasskeyButton;
  final bool isPasskeyLoading;
  final bool disabled;
  final VoidCallback onPasskeyPressed;
  final VoidCallback onOfflinePressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showPasskeyButton) ...[
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: (disabled || isPasskeyLoading) ? null : onPasskeyPressed,
              icon: isPasskeyLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: CyberNoirTheme.cyan400,
                      ),
                    )
                  : const Icon(
                      LucideIcons.fingerprint,
                      size: 18,
                      color: CyberNoirTheme.cyan400,
                    ),
              label: const Text(
                'Unlock with Device Passkey',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: CyberNoirTheme.cyan400,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: CyberNoirTheme.cyan500.withValues(alpha: 0.08),
                side: BorderSide(
                  color: CyberNoirTheme.cyan400.withValues(alpha: 0.38),
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          width: double.infinity,
          height: 42,
          child: OutlinedButton.icon(
            onPressed: disabled ? null : onOfflinePressed,
            icon: const Icon(
              LucideIcons.hardDrive,
              size: 16,
              color: CyberNoirTheme.emeraldGreen,
            ),
            label: const Text(
              'Continue Offline · Local Mode',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: CyberNoirTheme.textSecondary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: CyberNoirTheme.boardCard.withValues(alpha: 0.65),
              side: const BorderSide(color: CyberNoirTheme.boardBorder),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
