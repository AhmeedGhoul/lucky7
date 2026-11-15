import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'network_health.dart';

/// "Saved 14:05." today, "Saved 12 Nov, 14:05." on another day.
String formatSavedAt(DateTime savedAt, DateTime now) {
  final local = savedAt.toLocal();
  final n = now.toLocal();
  final sameDay =
      local.year == n.year && local.month == n.month && local.day == n.day;
  return DateFormat(sameDay ? 'HH:mm' : 'd MMM, HH:mm').format(local);
}

/// V29: a slim bar above the tabs while the app shows the phone's saved copy.
/// - Offline: "You're offline" (no network on the phone).
/// - Server waking up: "Server is waking up" with a small spinner; tap to ask again.
/// - When live data is back: "Back online" for 2 seconds, then the bar folds away.
/// Nothing is shown while online. Text wraps (no clipping at 200 % text size).
class ConnectionBanner extends ConsumerStatefulWidget {
  const ConnectionBanner({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  /// How long "Back online" stays.
  static const backOnlineFor = Duration(seconds: 2);

  @override
  ConsumerState<ConnectionBanner> createState() => _ConnectionBannerState();
}

class _ConnectionBannerState extends ConsumerState<ConnectionBanner> {
  bool _backOnline = false;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<NetworkHealth>(networkHealthProvider, (prev, next) {
      if (prev != null && !prev.isOnline && next.isOnline) {
        setState(() => _backOnline = true);
        _hide?.cancel();
        _hide = Timer(ConnectionBanner.backOnlineFor, () {
          if (mounted) setState(() => _backOnline = false);
        });
      } else if (!next.isOnline && _backOnline) {
        _hide?.cancel();
        setState(() => _backOnline = false);
      }
    });
    final health = ref.watch(networkHealthProvider);
    final l10n = context.l10n;
    final c = context.colors;

    Widget? bar;
    if (!health.isOnline) {
      final offline = health.reachability == Reachability.offline;
      final since = health.showingSavedSince;
      bar = _Bar(
        key: ValueKey(health.reachability),
        color: offline ? c.warning : c.info,
        leading: offline
            ? Icon(Icons.cloud_off_outlined, color: c.warning, size: 20)
            : SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: c.info),
              ),
        title: offline ? l10n.netOfflineTitle : l10n.netWakingTitle,
        body: [
          l10n.netSavedData,
          if (since != null)
            l10n.netSavedAt(formatSavedAt(since, widget.now())),
        ].join(' '),
        action: offline ? null : l10n.netRetry,
        onAction: offline
            ? null
            : () => ref.read(networkHealthProvider.notifier).checkNow(),
      );
    } else if (_backOnline) {
      bar = _Bar(
        key: const ValueKey('back'),
        color: c.success,
        leading: Icon(Icons.cloud_done_outlined, color: c.success, size: 20),
        title: l10n.netBackOnline,
      );
    }

    final duration = context.motion(const Duration(milliseconds: 200));
    return AnimatedSize(
      duration: duration,
      alignment: Alignment.bottomCenter,
      child: AnimatedSwitcher(
        duration: duration,
        child: bar ?? const SizedBox(width: double.infinity),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    super.key,
    required this.color,
    required this.leading,
    required this.title,
    this.body,
    this.action,
    this.onAction,
  });

  final Color color;
  final Widget leading;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: c.tintOf(color),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: color.withValues(alpha: 0.4)),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.md,
            vertical: Space.xs,
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (body != null) TextSpan(text: '  $body'),
                    ],
                  ),
                  style: context.text.bodySmall?.copyWith(color: c.textPrimary),
                ),
              ),
              if (action != null) ...[
                const SizedBox(width: Space.xs),
                TextButton(
                  key: const Key('net.retry'),
                  onPressed: onAction,
                  child: Text(action!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
