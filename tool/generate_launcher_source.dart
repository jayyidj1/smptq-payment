import 'dart:io';

import 'package:image/image.dart' as image;

const _sourcePath = 'asset/images/icon/logo.png';
const _iconPath = 'asset/images/icon/app_icon.png';
const _foregroundPath = 'asset/images/icon/app_icon_foreground.png';

void main() {
  final source = image.decodeImage(File(_sourcePath).readAsBytesSync());
  if (source == null) {
    throw StateError('Logo tidak dapat dibaca: $_sourcePath');
  }

  const canvasSize = 1024;
  const logoWidth = 820;
  final logoHeight = (source.height * logoWidth / source.width).round();
  final logo = image.copyResize(
    source,
    width: logoWidth,
    height: logoHeight,
    interpolation: image.Interpolation.average,
  );
  final logoX = (canvasSize - logoWidth) ~/ 2;
  final logoY = (canvasSize - logoHeight) ~/ 2;

  final foreground = image.Image(
    width: canvasSize,
    height: canvasSize,
    numChannels: 4,
  );
  image.fill(
    foreground,
    color: image.ColorRgba8(0, 0, 0, 0),
  );
  image.compositeImage(foreground, logo, dstX: logoX, dstY: logoY);

  final icon = image.Image(
    width: canvasSize,
    height: canvasSize,
    numChannels: 4,
  );
  image.fill(
    icon,
    color: image.ColorRgba8(232, 245, 233, 255),
  );
  image.compositeImage(icon, foreground);

  File(_foregroundPath).writeAsBytesSync(image.encodePng(foreground));
  File(_iconPath).writeAsBytesSync(image.encodePng(icon));
}
