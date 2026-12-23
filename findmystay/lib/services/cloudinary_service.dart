import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show XFile;

class CloudinaryUploadResult {
  final String url;
  final String publicId;

  const CloudinaryUploadResult({
    required this.url,
    required this.publicId,
  });
}

class CloudinaryService {
  static const String cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'u9m2lrzz',
  );
  static const String uploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'findmystay_unsigned',
  );

  static Future<CloudinaryUploadResult> uploadImage(
    File image, {
    required String folder,
  }) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      throw StateError('Sign in before uploading an image.');
    }
    if (cloudName.isEmpty || uploadPreset.isEmpty) {
      throw StateError('Configure the Cloudinary cloud name and upload preset.');
    }
    // bytes work on web as well as Android; File methods do not
    final bytes = await XFile(image.path).readAsBytes();
    if (bytes.length > 10 * 1024 * 1024) {
      throw ArgumentError('Image exceeds the 10 MB upload limit.');
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..fields['folder'] = 'findmystay/$folder/$userId'
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'upload.jpg'));

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 60),
    );
    final response = await http.Response.fromStream(streamedResponse);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid image upload response.');
    }
    if (response.statusCode != 200) {
      final error = decoded['error'];
      final message = error is Map<String, dynamic> ? error['message'] : null;
      throw Exception(
        message ?? 'Image upload failed (${response.statusCode})',
      );
    }

    final url = decoded['secure_url'];
    final publicId = decoded['public_id'];
    if (url is! String || publicId is! String) {
      throw const FormatException('Image upload response is missing its URL.');
    }

    return CloudinaryUploadResult(url: url, publicId: publicId);
  }
}
