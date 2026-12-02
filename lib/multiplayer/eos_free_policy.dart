/// Online play must be explicitly approved for the free EOS services before
/// each release. There is no paid provider, paid plan, or metered fallback.
class EosFreePolicy {
  EosFreePolicy({Duration Function()? elapsed}) : _elapsed = elapsed ?? _clock;

  static final _watch = Stopwatch()..start();
  static Duration _clock() => _watch.elapsed;
  static const window = Duration(minutes: 1);

  // Match the published EOS per-user lobby request frequency (30/min).
  // This client-side guard is not a daily allowance or a billing quota.
  static const maxRequestsPerWindow = 30;

  final Duration Function() _elapsed;
  final _requests = <String, List<Duration>>{};
  Duration? _blockedUntil;
  EosLimitSource? _limitSource;

  static bool allows({
    required bool freeServicesConfirmed,
    required List<String> credentials,
  }) =>
      freeServicesConfirmed &&
      credentials.length == 5 &&
      credentials.every((value) => value.trim().isNotEmpty);

  /// The remaining wait is an app-side cooldown, not a prediction of when
  /// the service quota resets. Uses monotonic time across screens and links.
  EosUsageLimited? get activeLimit {
    final until = _blockedUntil;
    final source = _limitSource;
    if (until == null || source == null) return null;
    final remaining = until - _elapsed();
    return remaining > Duration.zero
        ? EosUsageLimited(source: source, retryAfter: remaining)
        : null;
  }

  void _block(Duration until, EosLimitSource source) {
    if (_blockedUntil == null ||
        until >= _blockedUntil! ||
        activeLimit == null) {
      _blockedUntil = until;
      _limitSource = source;
    }
  }

  /// Keep operation-specific history until a limit is reached, then pause
  /// new online requests. Cleanup, P2P gameplay and local play stay available.
  void reserve(String operation) {
    final limit = activeLimit;
    if (limit != null) throw limit;
    final now = _elapsed();
    final requests = _requests.putIfAbsent(operation, () => []);
    requests.removeWhere((sentAt) => now - sentAt >= window);
    if (requests.length >= maxRequestsPerWindow) {
      final until = requests.first + window;
      _block(until, EosLimitSource.local);
      throw EosUsageLimited(
        source: EosLimitSource.local,
        retryAfter: until - now,
      );
    }
    requests.add(now);
  }

  /// EOS may reject traffic below the local ceiling (e.g. deployment quotas).
  /// Retry manually after a minute; the provider may still impose a limit.
  bool observeFailure(String reason) {
    final normalized = reason.toLowerCase();
    if (!const [
      'toomanyrequests',
      'limitexceeded',
      'quotaexceeded',
    ].any(normalized.contains)) {
      return false;
    }
    _block(_elapsed() + window, EosLimitSource.service);
    return true;
  }
}

enum EosLimitSource { local, service }

class EosUsageLimited implements Exception {
  const EosUsageLimited({required this.source, required this.retryAfter});
  final EosLimitSource source;
  final Duration retryAfter;

  int get retrySeconds =>
      (retryAfter.inMicroseconds + 999999) ~/ Duration.microsecondsPerSecond;
}
