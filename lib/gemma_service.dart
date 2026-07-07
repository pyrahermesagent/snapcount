import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:image/image.dart' as img;

/// A single item the model recognized on the photo.
class DetectedItem {
  const DetectedItem({required this.name, required this.quantity});

  final String name;
  final int quantity;
}

/// Result of one photo analysis.
class AnalysisResult {
  const AnalysisResult({required this.items, required this.rawResponse});

  final List<DetectedItem> items;
  final String rawResponse;
}

/// Wraps everything related to the on-device Gemma 4 E2B model:
/// download management and photo analysis.
class GemmaService {
  GemmaService._();

  static final GemmaService instance = GemmaService._();

  /// Gemma 4 E2B instruction-tuned, LiteRT-LM bundle (~2.4 GB, multimodal).
  /// The litert-community repo is public — no HuggingFace token required.
  static const modelUrl =
      'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm';
  static const modelFilename = 'gemma-4-E2B-it.litertlm';

  static const _prompt = '''
Look carefully at this photo and list every distinct physical item you can see.
Count how many of each item there are.

Respond with ONLY a JSON array, no other text, in exactly this format:
[{"name": "item name", "quantity": 1}]

Rules:
- One entry per distinct item type, with its total count as "quantity".
- Use short lowercase singular names (e.g. "apple", not "Three red apples").
- Ignore the background (walls, floor, sky) — only count objects.
''';

  InferenceModel? _model;

  Future<bool> isModelInstalled() =>
      FlutterGemma.isModelInstalled(modelFilename);

  /// Downloads the model, reporting progress as 0–100.
  Future<void> downloadModel(void Function(int progress) onProgress) async {
    await FlutterGemma.installModel(
      modelType: ModelType.gemma4,
    ).fromNetwork(modelUrl).withProgress(onProgress).install();
  }

  Future<void> deleteModel() async {
    await close();
    await FlutterGemma.uninstallModel(modelFilename);
  }

  Future<InferenceModel> _getModel() async {
    return _model ??= await FlutterGemma.getActiveModel(
      maxTokens: 4096,
      preferredBackend: PreferredBackend.gpu,
      supportImage: true,
      maxNumImages: 1,
    );
  }

  /// Sends the photo to Gemma and parses the returned item list.
  Future<AnalysisResult> analyzePhoto(Uint8List photoBytes) async {
    final model = await _getModel();
    final chat = await model.createChat(
      supportImage: true,
      temperature: 0.1,
      modelType: ModelType.gemma4,
    );

    await chat.addQueryChunk(
      Message.withImages(
        text: _prompt,
        imageBytes: [_downscale(photoBytes)],
        isUser: true,
      ),
    );

    final buffer = StringBuffer();
    await for (final response in chat.generateChatResponseAsync()) {
      if (response is TextResponse) buffer.write(response.token);
    }
    final raw = buffer.toString().trim();

    return AnalysisResult(items: _parseItems(raw), rawResponse: raw);
  }

  /// Camera photos can be 10+ MP; the vision encoder works on small tiles,
  /// so resize before handing the image to the model.
  Uint8List _downscale(Uint8List bytes, {int maxSide = 1024}) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    if (decoded.width <= maxSide && decoded.height <= maxSide) {
      return Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
    }
    final resized = decoded.width >= decoded.height
        ? img.copyResize(decoded, width: maxSide)
        : img.copyResize(decoded, height: maxSide);
    return Uint8List.fromList(img.encodeJpg(resized, quality: 90));
  }

  /// Extracts the JSON array from the model output, tolerating markdown
  /// fences and surrounding prose.
  List<DetectedItem> _parseItems(String raw) {
    final start = raw.indexOf('[');
    final end = raw.lastIndexOf(']');
    if (start == -1 || end == -1 || end <= start) return const [];

    try {
      final decoded = jsonDecode(raw.substring(start, end + 1));
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) {
            final name = e['name']?.toString().trim();
            final quantity = e['quantity'] is num
                ? (e['quantity'] as num).toInt()
                : int.tryParse('${e['quantity']}');
            if (name == null || name.isEmpty) return null;
            return DetectedItem(name: name, quantity: quantity ?? 1);
          })
          .whereType<DetectedItem>()
          .toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> close() async {
    await _model?.close();
    _model = null;
  }
}
