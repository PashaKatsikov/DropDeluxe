// One-off tool to prepare the app icon for flutter_launcher_icons.
//
// It takes the source Icon.png (a fully opaque square render of the
// balancing-platform scene) and produces two derived assets:
//  - assets/generated/icon_legacy.png    -> square 1024x1024, used for the
//    classic (non-adaptive) launcher icon. This is basically the source
//    image resized to a canonical size, already bleeding edge-to-edge.
//  - assets/generated/icon_adaptive_fg.png -> a slightly zoomed & center
//    cropped version so that after Android applies its adaptive-icon safe
//    zone (icon is shown through a mask that only reveals the center ~66%
//    of the 108dp foreground layer) the focal object (the seesaw with the
//    balls) still reads clearly and is not chopped off, while the image
//    still fully bleeds to the edges with no transparent/empty padding.
//
// Run with: dart run tool/prepare_icon.dart
import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  // Icon source overridden for THIS release — icon2 (neon-ball art)
  // replaces the earlier Icon.png. Keep the tool as the single place
  // that knows which source PNG becomes the launcher icon.
  final srcPath = 'assets/Drop_Deluxe_additional_assets/icon2.png';
  final bytes = File(srcPath).readAsBytesSync();
  final src = img.decodeImage(bytes);
  if (src == null) {
    stderr.writeln('Could not decode $srcPath');
    exit(1);
  }

  stdout.writeln('Source icon: ${src.width}x${src.height}, '
      'hasAlpha=${src.hasAlpha}');

  // Make sure it's square (crop to the largest centered square if not).
  final side = src.width < src.height ? src.width : src.height;
  final squared = (src.width == src.height)
      ? src
      : img.copyCrop(
          src,
          x: (src.width - side) ~/ 2,
          y: (src.height - side) ~/ 2,
          width: side,
          height: side,
        );

  const canonicalSize = 1024;
  final legacy = img.copyResize(
    squared,
    width: canonicalSize,
    height: canonicalSize,
    interpolation: img.Interpolation.average,
  );

  final outDir = Directory('assets/generated');
  if (!outDir.existsSync()) outDir.createSync(recursive: true);

  File('${outDir.path}/icon_legacy.png').writeAsBytesSync(img.encodePng(legacy));

  // For the adaptive foreground: zoom in ~14% and crop back to canonical
  // size. Android's adaptive icon mask reveals only the center safe zone,
  // so a mild zoom guarantees there is no leftover flat background ring
  // showing at the very edge while keeping the whole seesaw (which already
  // occupies the safe center of the source art) intact.
  const zoom = 1.14;
  final zoomedSize = (canonicalSize * zoom).round();
  final zoomed = img.copyResize(
    squared,
    width: zoomedSize,
    height: zoomedSize,
    interpolation: img.Interpolation.average,
  );
  final fg = img.copyCrop(
    zoomed,
    x: (zoomedSize - canonicalSize) ~/ 2,
    y: (zoomedSize - canonicalSize) ~/ 2,
    width: canonicalSize,
    height: canonicalSize,
  );
  File('${outDir.path}/icon_adaptive_fg.png').writeAsBytesSync(img.encodePng(fg));

  stdout.writeln('Wrote ${outDir.path}/icon_legacy.png '
      '(${legacy.width}x${legacy.height})');
  stdout.writeln('Wrote ${outDir.path}/icon_adaptive_fg.png '
      '(${fg.width}x${fg.height})');
}
