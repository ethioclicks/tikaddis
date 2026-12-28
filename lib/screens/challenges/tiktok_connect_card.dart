import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../widgets/app_toast.dart';
import 'challenge_ui.dart';

/// True when [raw] is an https URL on tiktok.com or one of its subdomains,
/// with no credentials and no explicit port. Checked before the connect URL
/// from the server is opened.
bool isTikTokAuthUrl(Object? raw) {
  if (raw is! String) return false;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasAuthority) return false;
  if (uri.scheme.toLowerCase() != 'https') return false;
  if (uri.userInfo.isNotEmpty || uri.hasPort) return false;
  final host = uri.host.toLowerCase();
  return host == 'tiktok.com' || host.endsWith('.tiktok.com');
}

/// Reads the authorize URL from the connect-url response, which is either a
/// plain string or an object with `url` (or `authorizeUrl` / `connectUrl`).
String? connectUrlFrom(Object? data) {
  if (data is String) return data;
  if (data is Map) {
    for (final k in const ['url', 'authorizeUrl', 'connectUrl']) {
      if (data[k] is String) return data[k] as String;
    }
  }
  return null;
}

/// Opens a URL outside the app. Replaceable in tests.
typedef ExternalLauncher = Future<bool> Function(Uri uri);

Future<bool> _launchExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Shows whether the influencer's TikTok account is connected, with connect
/// (opens TikTok in the browser) and disconnect.
class TikTokConnectCard extends ConsumerStatefulWidget {
  const TikTokConnectCard({super.key, this.launcher = _launchExternal});

  final ExternalLauncher launcher;

  @override
  ConsumerState<TikTokConnectCard> createState() => _TikTokConnectCardState();
}

class _TikTokConnectCardState extends ConsumerState<TikTokConnectCard>
    with WidgetsBindingObserver {
  bool _busy = false;
  String? _error;

  /// Set after TikTok was opened, so the status reloads on return.
  bool _awaitingReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingReturn) {
      _awaitingReturn = false;
      ref.invalidate(tikTokStatusProvider);
    }
  }

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      final res = await ref.read(apiServiceProvider).getTikTokConnectUrl();
      final url = connectUrlFrom(res.data);
      if (!isTikTokAuthUrl(url)) {
        error =
            'The connect link from the server is not a TikTok link, so it '
            'was not opened.';
      } else {
        _awaitingReturn = true;
        final opened = await widget.launcher(Uri.parse(url!.trim()));
        if (!opened) {
          _awaitingReturn = false;
          error = 'Could not open TikTok. Try again.';
        }
      }
    } catch (e) {
      _awaitingReturn = false;
      error = challengeErrorMessage(e, 'Could not start the TikTok connection.');
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect TikTok?'),
        content: const Text(
          'Views and likes of your submitted videos can no longer be '
          'collected until you connect again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiServiceProvider).disconnectTikTok();
      ref.invalidate(tikTokStatusProvider);
      if (mounted) AppToast.success(context, 'TikTok account disconnected.');
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = challengeErrorMessage(
            e,
            'Could not disconnect your TikTok account.',
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(tikTokStatusProvider);
    final value = status.valueOrNull;

    Widget body;
    if (value == null) {
      body = status.hasError
          ? InlineErrorBanner(
              message: challengeErrorMessage(
                status.error!,
                'Could not load your TikTok connection.',
              ),
              onRetry: () => ref.invalidate(tikTokStatusProvider),
            )
          : const SizedBox(
              height: 40,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            );
    } else if (value.connected) {
      final name = value.displayName;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name != null && name.isNotEmpty
                ? 'Connected as $name. Views and likes of your submitted '
                      'videos are read from this account.'
                : 'Connected. Views and likes of your submitted videos are '
                      'read from this account.',
            style: const TextStyle(color: AppColors.neutral700, fontSize: 14),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _busy ? null : _disconnect,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: Text(_busy ? 'Disconnecting…' : 'Disconnect'),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Connect your TikTok account before you submit a video. Only '
            'videos from the connected account count.',
            style: TextStyle(color: AppColors.neutral700, fontSize: 14),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : _connect,
            icon: const Icon(Icons.link, size: 18),
            label: Text(_busy ? 'Opening TikTok…' : 'Connect TikTok'),
          ),
          if (_awaitingReturn) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => ref.invalidate(tikTokStatusProvider),
              child: const Text('I connected, refresh status'),
            ),
          ],
        ],
      );
    }

    return ChallengeSection(
      title: 'TikTok account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            InlineErrorBanner(message: _error!),
            const SizedBox(height: 10),
          ],
          body,
        ],
      ),
    );
  }
}
