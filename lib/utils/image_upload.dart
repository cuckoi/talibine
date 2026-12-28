import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Shared gallery pick + multipart upload used by EstateForm and ProjectsForm.
/// Returns the uploaded URLs (one per successful file).
Future<List<String>> pickAndUploadImages(BuildContext context) async {
  final files = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 80);
  if (files.isEmpty) return const [];
  final urls = <String>[];
  for (final f in files) {
    final url = await _upload(f);
    if (url != null) {
      urls.add(url);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bir resim yüklenemedi')),
      );
    }
  }
  return urls;
}

Future<String?> _upload(XFile f) async {
  final req = http.MultipartRequest('POST', Uri.parse(Constants.uploads))
    ..files.add(http.MultipartFile.fromBytes('file', await f.readAsBytes(), filename: f.name));
  final res = await req.send();
  final body = await res.stream.bytesToString();
  if (res.statusCode != 200) return null;
  return (jsonDecode(body) as Map)['url'] as String?;
}

/// Reusable image strip: existing thumbnails with a remove ✕ plus an "add"
/// button at the end.
class ImagePickerStrip extends StatelessWidget {
  const ImagePickerStrip({
    super.key,
    required this.images,
    required this.onAdd,
    required this.onRemove,
  });
  final List<String> images;
  final VoidCallback onAdd;
  final void Function(String url) onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final url in images)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Image.network(url, width: 96, height: 96, fit: BoxFit.cover),
                Positioned(
                  top: 2,
                  right: 2,
                  child: InkWell(
                    onTap: () => onRemove(url),
                    child: const CircleAvatar(
                      radius: 11,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_photo_alternate),
          label: const Text('Resim ekle'),
        ),
      ],
    );
  }
}
