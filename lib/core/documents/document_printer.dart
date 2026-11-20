import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:printing/printing.dart';

/// Sends a finished PDF to the system print dialog, or saves it as a file (specs/005 research R13).
class DocumentPrinter {
  const DocumentPrinter({this.canPrint = _always});

  /// Asked before every print. Slice 008: false while the account is suspended. Saving a file
  /// is never blocked, so a suspended clinic can still export.
  final bool Function() canPrint;

  static bool _always() => true;

  /// Opens the print dialog with [bytes]. Returns false when printing could not start.
  Future<bool> print(Uint8List bytes, {required String name}) async {
    if (!canPrint()) {
      return false;
    }
    try {
      return await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
    } on Object {
      return false;
    }
  }

  /// Asks where to save [bytes]; returns false when the person cancelled or saving failed.
  Future<bool> save(Uint8List bytes, {required String fileName}) async {
    try {
      final FileSaveLocation? where = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(label: 'PDF', extensions: <String>['pdf']),
        ],
      );
      if (where == null) {
        return false;
      }
      await XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName).saveTo(where.path);
      return true;
    } on Object {
      return false;
    }
  }

  /// Asks where to save [bytes] of another kind (an Excel file: [typeLabel] `Excel`, [extension]
  /// `xlsx`); returns false when the person cancelled or saving failed.
  Future<bool> saveFile(
    Uint8List bytes, {
    required String fileName,
    required String typeLabel,
    required String extension,
    required String mimeType,
  }) async {
    try {
      final FileSaveLocation? where = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(label: typeLabel, extensions: <String>[extension]),
        ],
      );
      if (where == null) {
        return false;
      }
      await XFile.fromData(bytes, mimeType: mimeType, name: fileName).saveTo(where.path);
      return true;
    } on Object {
      return false;
    }
  }
}
