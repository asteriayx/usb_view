import 'dart:io';
import 'package:image/image.dart' as img;

Future<void> main() async {
  final src = File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png');
  if (!src.existsSync()) {
    print('Source icon not found');
    exit(1);
  }

  final srcBytes = await src.readAsBytes();
  final image = img.decodePng(srcBytes);
  if (image == null) {
    print('Failed to decode PNG');
    exit(1);
  }

  // Resize to 1024x1024 for iOS App Store icon
  final resized = img.copyResize(image, width: 1024, height: 1024, interpolation: img.Interpolation.cubic);
  final outBytes = img.encodePng(resized);

  final iconDir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  await File('$iconDir/Icon-App-1024x1024@1x.png').writeAsBytes(outBytes);
  print('Created 1024x1024 icon from ${image.width}x${image.height} source');
}
