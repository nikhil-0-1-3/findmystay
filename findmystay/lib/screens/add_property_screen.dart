import 'dart:io';
import 'package:image_picker/image_picker.dart';

Future<List<File>> pickPropertyImages() async {
  final picker = ImagePicker();

  final images = await picker.pickMultiImage(
    imageQuality: 80,
    maxWidth: 1600,
  );

  return images.map((image) => File(image.path)).toList();
}