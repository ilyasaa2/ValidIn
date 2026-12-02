import 'package:flutter/material.dart';
import '../../state/ui_state.dart';
import '../../theme/app_theme.dart';

class StateView<T> extends StatelessWidget {
  const StateView({
    super.key,
    required this.state,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyTitle = 'Belum ada data',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
  });

  final UiState<T> state;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;

  static String formatSavedTime(DateTime? savedAt) {
    if (savedAt == null) return 'baru saja';
    final local = savedAt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return 'pukul $hh:$mm WIB';
  }

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      Idle() || Loading(previous: null) => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text(
                  'Memuat data dari layanan ValidIn...',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      Loading(:final previous?) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(4)),
                child: LinearProgressIndicator(minHeight: 3),
              ),
            ),
            builder(previous),
          ],
        ),
      Failure(:final message, previous: null) => _ErrorCard(
          message: message,
          onRetry: onRetry,
        ),
      Failure(:final message, :final previous?) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BannerNotice(
              icon: Icons.error_outline,
              backgroundColor: const Color(0xFFFEF2F2),
              borderColor: const Color(0xFFFCA5A5),
              textColor: const Color(0xFF991B1B),
              iconColor: AppTheme.sealRed,
              message: message,
              actionLabel: 'Coba lagi',
              onAction: onRetry,
            ),
            const SizedBox(height: 12),
            builder(previous),
          ],
        ),
      Success(:final data, :final fromCache, :final savedAt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (fromCache) ...[
              _BannerNotice(
                icon: Icons.cloud_off,
                backgroundColor: AppTheme.sealAmberBg,
                borderColor: AppTheme.sealAmberBorder,
                textColor: const Color(0xFF92400E),
                iconColor: AppTheme.sealAmber,
                message:
                    'Offline — data tersimpan ${formatSavedTime(savedAt)}',
                actionLabel: 'Coba lagi',
                onAction: onRetry,
              ),
              const SizedBox(height: 12),
            ],
            if (isEmpty?.call(data) ?? false)
              _EmptyCard(
                icon: emptyIcon,
                title: emptyTitle,
                subtitle: emptySubtitle,
              )
            else
              builder(data),
          ],
        ),
    };
  }
}

class _BannerNotice extends StatelessWidget {
  const _BannerNotice({
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
    required this.iconColor,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final Color iconColor;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 40),
              foregroundColor: textColor,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 38,
              color: AppTheme.sealRed,
            ),
            const SizedBox(height: 10),
            const Text(
              'Gagal Memuat Data',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.navy900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text(
                  'Coba lagi',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.navy900,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: AppTheme.textSecondary),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
