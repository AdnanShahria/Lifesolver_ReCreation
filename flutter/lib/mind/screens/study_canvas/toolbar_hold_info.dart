part of '../study_canvas_screen.dart';

class _ToolbarFeatureInfo {
  const _ToolbarFeatureInfo({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
}

/// Triggers [onHoldInfo] after the user holds a toolbar item for 3 seconds
/// without interfering with taps or toolbar dragging.
class _ToolbarHoldInfoWrapper extends StatefulWidget {
  const _ToolbarHoldInfoWrapper({
    required this.onHoldInfo,
    required this.child,
  });

  final VoidCallback onHoldInfo;
  final Widget child;

  @override
  State<_ToolbarHoldInfoWrapper> createState() =>
      _ToolbarHoldInfoWrapperState();
}

class _ToolbarHoldInfoWrapperState extends State<_ToolbarHoldInfoWrapper> {
  Timer? _holdTimer;
  Offset? _downPos;

  void _cancel() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _downPos = null;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _cancel();
        _downPos = e.position;
        _holdTimer = Timer(const Duration(seconds: 3), () {
          if (!mounted) return;
          widget.onHoldInfo();
        });
      },
      onPointerMove: (e) {
        if (_downPos != null && (e.position - _downPos!).distance > 12) {
          _cancel();
        }
      },
      onPointerUp: (_) => _cancel(),
      onPointerCancel: (_) => _cancel(),
      child: widget.child,
    );
  }
}

