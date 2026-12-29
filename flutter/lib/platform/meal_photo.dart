import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

const _maxSide = 1600;

/// The picture, upright, at most [_maxSide] pixels and without location or other
/// camera metadata; null when [bytes] is not a readable picture.
Uint8List? prepareMealPhoto(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Exception {
    return null;
  }
  if (decoded == null) return null;
  var upright = img.bakeOrientation(decoded);
  if (upright.width > _maxSide || upright.height > _maxSide) {
    upright = img.copyResize(
      upright,
      width: upright.width >= upright.height ? _maxSide : null,
      height: upright.width < upright.height ? _maxSide : null,
    );
  }
  upright
    ..exif = img.ExifData()
    ..iccProfile = null
    ..textData = null;
  return img.encodeJpg(upright, quality: 85);
}

/// A meal photo from the camera or the gallery. Null when the user cancels; the
/// picture is empty when it cannot be read. Throws a `PlatformException` when
/// camera access is refused.
Future<Uint8List?> pickMealPhoto({required bool fromCamera}) async {
  final picked = await ImagePicker().pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    // Shrunk by the system first, which is much faster than doing it here.
    maxWidth: _maxSide.toDouble(),
    maxHeight: _maxSide.toDouble(),
    requestFullMetadata: false,
  );
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  // The picker's own copy may still carry the location.
  try {
    await File(picked.path).delete();
  } on FileSystemException {
    // Not ours to delete; the system clears its cache.
  }
  return await compute(prepareMealPhoto, bytes) ?? Uint8List(0);
}
