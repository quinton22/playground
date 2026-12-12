import 'package:material_ui/material_ui.dart';

/// Turn the ad banner on or off for the whole app.
const bool adsEnabled = true;

/// Standard mobile banner size (320 × 50 logical pixels).
const double adBannerHeight = 50;

/// A banner pinned to the bottom of the home screen.
///
/// Right now it only reserves the space and shows a placeholder. To serve real
/// ads, replace the body of [_AdContent] with your ad network's widget, for
/// example `google_mobile_ads`:
///
///  1. `flutter pub add google_mobile_ads`, then add the app IDs to
///     `AndroidManifest.xml` and `Info.plist`.
///  2. Make [_AdContent] a StatefulWidget that creates and loads a `BannerAd`
///     (use your ad unit ID) in `initState`, disposes it in `dispose`, and
///     returns `AdWidget(ad: ad)` once loaded.
///  3. Call `MobileAds.instance.initialize()` in `main()`.
///
/// Nothing else needs to change: the layout, sizing, and on/off switch
/// ([adsEnabled]) are already wired up.
class AdSlot extends StatelessWidget {
  const AdSlot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!adsEnabled) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        height: adBannerHeight,
        width: double.infinity,
        child: const _AdContent(),
      ),
    );
  }
}

/// The part to replace with a real ad. Fills an [adBannerHeight]-tall area.
class _AdContent extends StatelessWidget {
  const _AdContent();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      key: const ValueKey('ad-placeholder'),
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Text(
          'Ad placeholder',
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
