import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:synapse/features/catalog/domain/entities/preset.dart';

/// Reads the bundled preset from the app's assets (specs/003 research R2).
class PresetSource {
  const PresetSource({this.assetPath = 'assets/presets/clinic_catalog.json'});

  final String assetPath;

  Future<PresetCatalog> read() async {
    final String raw = await rootBundle.loadString(assetPath);
    return PresetCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
