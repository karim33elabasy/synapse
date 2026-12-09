import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';

/// The clinic logo on this PC (specs/006 research R12). It is downloaded once, and again whenever the clinic's
/// `brand.logo_path` or `brand.logo_version` changes (a new upload raises the version even at the same path).
/// Printing never waits long for it: a download is tried for at most [downloadTimeout], a failure is not retried
/// for [retryAfter], and an older copy prints meanwhile.
class LogoCache {
  LogoCache({
    required this.db,
    required this.settings,
    required this.download,
    this.downloadTimeout = const Duration(seconds: 3),
    this.retryAfter = const Duration(minutes: 5),
    Future<Directory> Function()? directory,
  }) : _directory = directory ?? getApplicationSupportDirectory;

  static const String _key = 'brand_logo';

  final AppDatabase db;
  final LocalDeviceSettingsDatasource settings;

  /// Fetches the file at a storage path. Throws when offline.
  final Future<Uint8List> Function(String path) download;
  final Duration downloadTimeout;
  final Duration retryAfter;
  final Future<Directory> Function() _directory;

  String? _failedFor;
  DateTime? _failedAt;

  /// The web build has no files: the logo is kept in memory for the session (walkthrough: the receipt printed
  /// without the logo on the web, the file path threw).
  ({String key, Uint8List bytes})? _memory;

  /// True for PNG or JPEG bytes (checked by their first bytes); anything else is never printed.
  static bool isImage(List<int> b) =>
      (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) ||
      (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF);

  /// `path#version` of the clinic's logo, or null when it has none.
  Future<({String path, String key})?> _source() async {
    final DbRow? org = await db.getOptional('SELECT brand FROM ${Tables.organizations} LIMIT 1');
    try {
      final Object? d = jsonDecode((org?['brand'] as String?) ?? '{}');
      if (d is! Map<String, dynamic>) {
        return null;
      }
      final Object? p = d['logo_path'];
      if (p is! String || p.isEmpty) {
        return null;
      }
      return (path: p, key: '$p#${d['logo_version'] ?? 0}');
    } on Object {
      return null;
    }
  }

  Future<File> _file() async => File('${(await _directory()).path}/clinic_logo.bin');

  Future<List<int>?> _cached(File f) async {
    if (!f.existsSync()) {
      return null;
    }
    final Uint8List b = await f.readAsBytes();
    return isImage(b) ? b : null;
  }

  /// The logo bytes (PNG or JPEG), or null when the clinic has none or none could be had yet.
  Future<List<int>?> bytes() async {
    try {
      final ({String path, String key})? source = await _source();
      if (source == null) {
        return null;
      }
      if (kIsWeb) {
        return await _web(source);
      }
      final File f = await _file();
      final List<int>? cached = await _cached(f);
      if (cached != null && await settings.readValue(_key) == source.key) {
        return cached;
      }
      final DateTime now = DateTime.now();
      if (_failedFor == source.key &&
          _failedAt != null &&
          now.difference(_failedAt!) < retryAfter) {
        return cached;
      }
      try {
        final Uint8List fresh = await download(source.path).timeout(downloadTimeout);
        if (!isImage(fresh)) {
          throw const FormatException('not_an_image');
        }
        await f.writeAsBytes(fresh);
        await settings.writeValue(_key, source.key);
        _failedFor = null;
        return fresh;
      } on Object {
        // Offline, too slow, not allowed or not an image: an older copy still prints.
        _failedFor = source.key;
        _failedAt = now;
        return cached;
      }
    } on Object {
      return null;
    }
  }

  Future<List<int>?> _web(({String path, String key}) source) async {
    final ({String key, Uint8List bytes})? m = _memory;
    if (m != null && m.key == source.key) {
      return m.bytes;
    }
    final DateTime now = DateTime.now();
    if (_failedFor == source.key && _failedAt != null && now.difference(_failedAt!) < retryAfter) {
      return m?.bytes;
    }
    try {
      final Uint8List fresh = await download(source.path).timeout(downloadTimeout);
      if (!isImage(fresh)) {
        throw const FormatException('not_an_image');
      }
      _memory = (key: source.key, bytes: fresh);
      _failedFor = null;
      return fresh;
    } on Object {
      _failedFor = source.key;
      _failedAt = now;
      return m?.bytes;
    }
  }
}
