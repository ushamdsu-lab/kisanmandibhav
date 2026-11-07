import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../services/ad_service.dart';

/// Reusable Google Mobile Ads Banner Widget with auto-lifecycle, retry and error collapsing
class BannerAdWidget extends StatefulWidget {
  final AdSize adSize;
  final EdgeInsetsGeometry margin;
  final bool showAdBadge;
  final bool enabled;

  const BannerAdWidget({
    super.key,
    this.adSize = AdSize.banner,
    this.margin = const EdgeInsets.symmetric(vertical: 8),
    this.showAdBadge = false,
    this.enabled = true,
  });

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _bannerAd;
  bool _isAdLoaded = false;
  bool _hasFailed = false;
  int _retryCount = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  void _initAndLoad() {
    if (!AdService.isInitialized) {
      _retryTimer?.cancel();
      _retryTimer = Timer(const Duration(milliseconds: 700), () {
        if (mounted) _loadAd();
      });
      return;
    }
    _loadAd();
  }

  void _loadAd() {
    if (!widget.enabled || !AdService.enableAllAds || !AdService.isSupportedPlatform) {
      if (mounted) setState(() => _hasFailed = true);
      return;
    }

    final unitId = AdService.bannerAdUnitId;
    if (unitId.isEmpty) {
      if (mounted) setState(() => _hasFailed = true);
      return;
    }

    _bannerAd?.dispose();
    _bannerAd = BannerAd(
      adUnitId: unitId,
      size: widget.adSize,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (mounted) {
            setState(() {
              _isAdLoaded = true;
              _hasFailed = false;
              _retryCount = 0;
            });
          }
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('[BannerAdWidget] Failed to load banner ad (${error.code}): ${error.message}');
          ad.dispose();
          _bannerAd = null;
          if (mounted) {
            if (_retryCount < 2) {
              _retryCount++;
              final delay = _retryCount == 1 ? 4 : 8;
              debugPrint('[BannerAdWidget] Scheduling retry #$_retryCount in ${delay}s');
              _retryTimer?.cancel();
              _retryTimer = Timer(Duration(seconds: delay), () {
                if (mounted) _loadAd();
              });
            } else {
              setState(() {
                _isAdLoaded = false;
                _hasFailed = true;
              });
            }
          }
        },
      ),
    );

    _bannerAd?.load();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // If not loaded yet or failed, collapse cleanly without blank space
    if (!AdService.isSupportedPlatform || _hasFailed || !_isAdLoaded || _bannerAd == null) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: widget.margin,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showAdBadge)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                'विज्ञापन',
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          Container(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: AdWidget(ad: _bannerAd!),
          ),
        ],
      ),
    );
  }
}
