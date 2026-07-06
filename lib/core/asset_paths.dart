/// Central place for every asset path used across the app so a typo only
/// ever has to be fixed in one spot.
class AssetPaths {
  AssetPaths._();

  static const _gameplay = 'assets/Drop_Deluxe_gameplay_assets';
  static const _extra = 'assets/Drop_Deluxe_additional_assets';

  static const platformBase = '$_gameplay/balancing_platform_base_asset.webp';
  static const platformBeam =
      '$_gameplay/horizontal_balancing_platform_asset.webp';
  static const dropIndicator = '$_gameplay/drop_indicator_asset.webp';
  static const ballBlue = '$_gameplay/glossy_blue_sphere_asset.webp';
  static const ballTurquoise = '$_gameplay/turquoise_sphere_asset.webp';
  static const ballOrange = '$_gameplay/orange_sphere_asset.webp';
  static const ballMetallic = '$_gameplay/metallic_sphere_asset.webp';
  static const sixSpheres = '$_gameplay/six_spheres_asset.webp';
  static const bg1 = '$_gameplay/bg1_asset.webp';
  static const bg2 = '$_gameplay/bg2_asset.webp';
  static const bg3 = '$_gameplay/bg3_asset.webp';

  static const gameNameLogo = '$_extra/Game_Name.webp';
  static const loadingVertical = '$_extra/Vertical_Loading_Screen.webp';
  static const loadingHorizontal = '$_extra/Horizontal_Loading_Screen.webp';
  static const nowifiVertical = '$_extra/Vertical_Nowifi_Screen.webp';
  static const nowifiHorizontal = '$_extra/Horizontal_Nowifi_Screen.webp';
  static const notificationsVertical =
      '$_extra/Vertical_Notifications_Screen.webp';
  static const notificationsHorizontal =
      '$_extra/Horizontal_Notifications_Screen.webp';
  static const icon = '$_extra/Icon.png';

  /// Paths as they should be referenced from Flame's `images` cache, which
  /// is rooted at `assets/images/` by default. We point Flame's prefix at
  /// the shared `assets/` folder instead (see `Flame.images.prefix`
  /// configuration in `main.dart`), so these are relative to `assets/`.
  static String flame(String fullAssetPath) =>
      fullAssetPath.replaceFirst('assets/', '');
}
