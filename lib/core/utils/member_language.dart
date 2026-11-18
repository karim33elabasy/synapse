import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/utils/app_asset_loader.dart';
import 'package:synapse/core/utils/language_switcher.dart';

/// Each person on this PC keeps their own language, and the Egyptian Arabic speaks to them as a
/// woman or a man by their gender (`members.gender`, or `member_sessions.gender` saved at sign-in
/// until the staff list has synced).
///
/// [follow] is called when a member unlocks and when a person is picked on the lock screen, so
/// the PIN screen already speaks to them. Before anyone is picked (the sign-in screen at start),
/// the words are the ones last used on this PC: the language is kept by easy_localization and
/// the gender by [restoreLastGender].
class MemberLanguage {
  MemberLanguage({required this.db, required this.settings});

  /// The gender last applied on this PC ('male', 'female' or '' for not set).
  static const String lastGenderKey = 'language_last_gender';

  /// The language a member chose on this PC.
  static String languageKey(String memberId) => 'language_member_$memberId';

  final AppDatabase db;
  final LocalDeviceSettingsDatasource settings;

  String? _memberId;
  StreamSubscription<List<DbRow>>? _sub;

  /// A gender saved from "My panel" that the synced staff list has not caught up with yet.
  MemberGender? _pending;
  bool _hasPending = false;

  /// The member whose words are shown now (null before anyone is picked).
  String? get memberId => _memberId;

  /// Before the first words load: the gender last used on this PC.
  Future<void> restoreLastGender() async {
    try {
      AppAssetLoader.gender = MemberGender.fromValue(await settings.readValue(lastGenderKey));
    } on Object {
      // A missing value keeps the base (female) forms.
    }
  }

  /// Wires the language list to this class. Called once by the app.
  void start() {
    LanguageSwitcher.onMemberChoice = (Locale locale) async {
      final String? id = _memberId;
      if (id != null) {
        await settings.writeValue(languageKey(id), AppLanguage.fromLocale(locale).tag);
      }
    };
  }

  /// Shows the words of [memberId]: their language (when they chose one on this PC) and their
  /// gender, followed live so a change made in Settings or "My panel" applies at once.
  Future<void> follow(String memberId) async {
    if (_memberId == memberId && _sub != null) {
      return;
    }
    _memberId = memberId;
    _hasPending = false;
    await _sub?.cancel();
    final AppLanguage? own = AppLanguage.fromTag(await _read(languageKey(memberId)));
    bool first = true;
    _sub = db
        .watch(
          'SELECT COALESCE(m.gender, s.${MemberSessionsCols.gender}) AS gender '
          'FROM ${Tables.memberSessions} s '
          'LEFT JOIN ${Tables.members} m ON m.id = s.id WHERE s.id = ?',
          parameters: <Object?>[memberId],
        )
        .listen((List<DbRow> rows) {
          MemberGender? gender = MemberGender.fromValue(
            rows.isEmpty ? null : rows.first['gender'] as String?,
          );
          if (_hasPending) {
            if (gender == _pending) {
              _hasPending = false;
            } else {
              gender = _pending;
            }
          }
          final Locale? locale = first ? own?.locale : null;
          first = false;
          unawaited(_apply(gender, locale));
        }, onError: (Object _) {});
  }

  /// The member set their own gender in "My panel" (saved on the server): applied now, before
  /// the staff list syncs back.
  Future<void> setOwnGender(String memberId, MemberGender? gender) async {
    if (_memberId == memberId) {
      _pending = gender;
      _hasPending = true;
      await _apply(gender, null);
    }
  }

  Future<void> _apply(MemberGender? gender, Locale? locale) async {
    try {
      await settings.writeValue(lastGenderKey, gender?.value ?? '');
    } on Object {
      // The words still change; only the next start would show the older forms.
    }
    await LanguageSwitcher.applyMember(gender: gender, locale: locale);
  }

  Future<String?> _read(String key) async {
    try {
      return await settings.readValue(key);
    } on Object {
      return null;
    }
  }

  Future<void> dispose() async => _sub?.cancel();
}
