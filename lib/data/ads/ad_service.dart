import 'package:flutter/widgets.dart';

import 'ad_backend.dart';

/// Where an ad could appear. [assessment] is ALWAYS blocked.
enum AdPlacement {
  homeBanner,
  resultsBanner,
  resultsExitInterstitial,
  assessment,
}

/// Single entry point for ads. Default state: disabled.
///
/// Rules enforced here (and covered by tests):
/// - nothing is created/loaded unless [enabled] AND the user's consent is true;
/// - never during the assessment;
/// - interstitials only on leaving the results screen: at most [maxInterstitialsPerDay] per calendar day
///   (remembered across app restarts) and at least [minInterstitialGap] apart, so they spread over the day;
/// - every failure is swallowed (returns null/false), never thrown.
/// Remembers how many interstitials were shown today (survives app restarts).
abstract class AdLimitStore {
  int shownOn(String day);
  DateTime? lastShown();
  Future<void> record(String day, int count, DateTime at);
}

class InMemoryAdLimitStore implements AdLimitStore {
  String? _day;
  int _count = 0;
  DateTime? _last;
  @override
  int shownOn(String day) => _day == day ? _count : 0;
  @override
  DateTime? lastShown() => _last;
  @override
  Future<void> record(String day, int count, DateTime at) async {
    _day = day;
    _count = count;
    _last = at;
  }
}

class AdService {
  AdService({
    required this.enabled,
    required this.testMode,
    required AdBackend Function() backendFactory,
    DateTime Function()? clock,
    AdLimitStore? limits,
  })  : _factory = backendFactory,
        _clock = clock ?? DateTime.now,
        _limits = limits ?? InMemoryAdLimitStore();

  final bool enabled;
  final bool testMode;
  final AdBackend Function() _factory;
  final DateTime Function() _clock;
  final AdLimitStore _limits;

  /// Full-screen ads per calendar day (the product decision: 3 a day).
  static const int maxInterstitialsPerDay = 3;
  static const Duration minInterstitialGap = Duration(minutes: 30);

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  AdBackend? _backend;
  bool _initialized = false;

  bool _allowed(bool consent) => enabled && consent;

  Future<AdBackend?> _ensure(bool consent) async {
    if (!_allowed(consent)) return null;
    try {
      _backend ??= _factory();
      if (!_initialized) {
        await _backend!.initialize(testMode: testMode);
        _initialized = true;
      }
      return _backend;
    } catch (e) {
      debugPrint('AdService init failed: $e');
      return null;
    }
  }

  Future<Widget?> bannerFor(AdPlacement placement, {required bool consent}) async {
    if (placement != AdPlacement.homeBanner &&
        placement != AdPlacement.resultsBanner) {
      return null;
    }
    final b = await _ensure(consent);
    if (b == null) return null;
    try {
      return await b.createBanner();
    } catch (e) {
      debugPrint('Banner failed: $e');
      return null;
    }
  }

  /// Call when the user leaves the results screen. Never blocks navigation.
  Future<bool> maybeShowInterstitial(AdPlacement placement, {required bool consent}) async {
    if (placement != AdPlacement.resultsExitInterstitial) return false;
    final now = _clock();
    final day = _dayKey(now);
    final today = _limits.shownOn(day);
    if (today >= maxInterstitialsPerDay) return false;
    final last = _limits.lastShown();
    if (last != null && now.difference(last) < minInterstitialGap) return false;
    final b = await _ensure(consent);
    if (b == null) return false;
    try {
      await b.preloadInterstitial();
      final shown = await b.showInterstitialIfReady();
      if (shown) await _limits.record(day, today + 1, _clock());
      return shown;
    } catch (e) {
      debugPrint('Interstitial failed: $e');
      return false;
    }
  }
}
