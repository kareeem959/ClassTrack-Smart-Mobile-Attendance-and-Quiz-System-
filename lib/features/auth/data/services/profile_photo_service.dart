import 'dart:convert';

import 'package:image_picker/image_picker.dart';

/// Picks a small profile photo from the gallery and returns it as
/// base64, ready to store in `users/{uid}.photoBase64`.
///
/// Firebase Storage is not enabled on this project, so the photo is
/// kept small (downscaled + compressed) and stored in Firestore with a
/// strict size cap, enforced again in `firestore.rules`.
class ProfilePhotoService {
  /// Hard cap on the stored base64 string length (~195 KB of image).
  static const int maxPhotoBase64Length = 260000;

  static final ImagePicker _picker = ImagePicker();

  /// Returns the base64 photo, or null if the user cancelled.
  /// Throws a friendly [Exception] if the photo is still too large
  /// after downscaling, or picking fails (e.g. permission denied).
  static Future<String?> pickPhotoBase64() async {
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 60,
      );
    } catch (_) {
      throw Exception(
        'Could not open the gallery. Check photo permission and try again.',
      );
    }
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final encoded = base64Encode(bytes);
    if (encoded.length > maxPhotoBase64Length) {
      throw Exception(
        'That photo is too large. Please choose a smaller photo.',
      );
    }
    return encoded;
  }
}
