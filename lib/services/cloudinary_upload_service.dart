
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryUploadService {
  static const String _cloudName = 'wmepxrge';
  static const String _uploadPreset = 'ganv_rental_upload';
  static const int _maxFileBytes = 8 * 1024 * 1024;

  static Future<String> uploadListingPhoto(
    XFile image, {
    String folder = 'listings',
  }) async {
    final bytes = await image.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('Chuni hui photo khali hai.');
    }

    if (bytes.length > _maxFileBytes) {
      throw Exception('Photo 8 MB se chhoti honi chahiye.');
    }

    final extension = image.name.split('.').last.toLowerCase();
    const allowed = {'jpg', 'jpeg', 'png', 'webp'};

    if (!allowed.contains(extension)) {
      throw Exception('Sirf JPG, PNG ya WEBP photo upload karein.');
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = 'ganv_rental/$folder'
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: image.name,
        ),
      );

    final streamed = await request.send().timeout(
      const Duration(seconds: 60),
    );

    final response = await http.Response.fromStream(streamed);

    Map<String, dynamic> result;

    try {
      result = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Photo server se sahi jawab nahi mila.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = result['error'];
      final message = error is Map
          ? (error['message'] ?? 'Upload fail ho gaya.')
          : 'Upload fail ho gaya.';

      throw Exception(message.toString());
    }

    final url = result['secure_url']?.toString();

    if (url == null || url.isEmpty) {
      throw Exception('Photo URL nahi mili.');
    }

    return url;
  }
}
