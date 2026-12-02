/// Online play must be explicitly approved for the free EOS services before
/// each release. There is no paid provider, paid plan, or metered fallback.
class EosFreePolicy {
  EosFreePolicy({Duration Function()? elapsed}) : _elapsed = elapsed ?? _clock;

  static final _watch = Stopwatch()..start();
  static Duration _clock() => _watch.elapsed;
  static const window = Duration(minutes: 1);

  // Conservative per-device/process ceiling, below EOS's published per-user
  // lobby request limit (30/min). It is not a billing quota or a server quota.
  static const maxRequestsPerWindow = 12;

  final Duration Function() _elapsed;
  final _requests = <String, List<Duration>>{};
  Duration? _blockedUntil;

  static bool allows({
    required bool freeServicesConfirmed,
    required List<String> credentials,
  }) =>
      freeServicesConfirmed &&
      credentials.length == 5 &&
      credentials.every((value) => value.trim().isNotEmpty);

  /// Reject instead of retrying, switching providers, or upgrading a plan.
  /// Keep history across screens and links; do not count local/LAN play.
  void reserve(String operation) {
    final now = _elapsed();
    final blockedUntil = _blockedUntil;
    if (blockedUntil != null && now < blockedUntil) {
      throw const EosUsageLimited();
    }
    final requests = _requests.putIfAbsent(operation, () => []);
    requests.removeWhere((sentAt) => now - sentAt >= window);
    if (requests.length >= maxRequestsPerWindow) {
      throw const EosUsageLimited();
    }
    requests.add(now);
  }

  /// EOS may reject traffic below the local ceiling (e.g. deployment quotas).
  /// In that case pause new cloud operations for a minute. Keep cleanup
  /// available and leave local connections completely independent.
  bool observeFailure(String reason) {
    final normalized = reason.toLowerCase();
    if (!const [
      'toomanyrequests',
      'limitexceeded',
      'quotaexceeded',
    ].any(normalized.contains)) {
      return false;
    }
    _blockedUntil = _elapsed() + window;
    return true;
  }
}

class EosUsageLimited implements Exception {
  const EosUsageLimited();
}
