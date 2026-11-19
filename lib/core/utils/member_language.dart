import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/utils/app_asset_loader.dart';
import 'package:synapse/core/utils/language_switcher.dart';

/// Each person's interface language belongs to their ACCOUNT (`members.locale`, synced, and
/// `member_sessions.locale` saved at sign-in until the staff list has synced), so it follows them
/// to every PC, a new one included, and on a member switch. The Egyptian Arabic speaks to them
/// as a woman or a man by their gender (`members.gender`, or `member_sessions.gender`).
///
/// - Never chosen (null): Egyptian Arabic in the forms of their gender (the female forms when
///   the gender is not set).
/// - Chosen from the language list: that language wins, the two Egyptian entries fixing the
///   forms. The choice is saved online with `set_my_language` ([saveToAccount]); while that has
///   not worked (offline) it is kept on this PC and sent again on the next [follow].
///
/// [follow] is called when a member unlocks and when a person is picked on the lock screen, so
/// the PIN screen already speaks to them. Before anyone is picked (the sign-in screen at start),
/// the words are the ones last used on this PC: the language is kept by easy_localization and
/// the gender by [restoreLastGender].
class MemberLanguage {
  MemberLanguage({required this.db, required this.settings, this.saveToAccount});

  /// The gender last applied on this PC ('male', 'female' or '' for not set).
  static const String lastGenderKey = 'language_last_gender';

  /// The language a member last chose on this PC.
  static String languageKey(String memberId) => 'language_member_$memberId';

  /// '1' while the member's last choice has not reached their account yet.
  static String pendingKey(String memberId) => 'language_pending_$memberId';

  /// The language every member starts with until they choose one.
  static const Locale defaultLocale = Locale('ar', 'EG');

  final AppDatabase db;
  final LocalDeviceSettingsDatasource settings;

  /// Saves [tag] to the account of [memberId]; false when it did not work (no internet, no saved
  /// sign-in). Null in tests: choices stay on this PC.
  final Future<bool> Function(String memberId, String? tag)? saveToAccount;

  String? _memberId;
  StreamSubscription<List<DbRow>>? _sub;

  /// A gender saved from "My panel" that the synced staff list has not caught up with yet.
  MemberGender? _pending;
  bool _hasPending = false;

  /// A language chosen here that the synced staff list has not caught up with yet.
  String? _pendingTag;
  bool _hasPendingTag = false;

  /// The language of the member shown now (their account's, or the one chosen here).
  String? _shownTag;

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
    LanguageSwitcher.onMemberChoice = (AppLanguage language) async {
      final String? id = _memberId;
      if (id == null) {
        return;
      }
      _pendingTag = language.tag;
      _hasPendingTag = true;
      await _write(languageKey(id), language.tag);
      await _write(pendingKey(id), '1');
      unawaited(_upload(id, language.tag));
    };
  }

  /// Shows the words of [memberId]: their account language and their gender, followed live so a
  /// change made on another PC, in Settings or in "My panel" applies at once.
  Future<void> follow(String memberId) async {
    if (_memberId == memberId && _sub != null) {
      return;
    }
    _memberId = memberId;
    _hasPending = false;
    _hasPendingTag = false;
    _shownTag = null;
    LanguageSwitcher.memberLanguageActive = true;
    await _sub?.cancel();
    if (await _read(pendingKey(memberId)) == '1') {
      // Chosen on this PC while offline: shown now and sent again.
      final String? tag = await _read(languageKey(memberId));
      if (AppLanguage.fromTag(tag) != null) {
        _pendingTag = tag;
        _hasPendingTag = true;
        unawaited(_upload(memberId, tag));
      }
    }
    _sub = db
        .watch(
          'SELECT COALESCE(m.gender, s.${MemberSessionsCols.gender}) AS gender, '
          'COALESCE(m.${MembersCols.locale}, s.${MemberSessionsCols.locale}) AS locale '
          'FROM ${Tables.memberSessions} s '
          'LEFT JOIN ${Tables.members} m ON m.id = s.id WHERE s.id = ?',
          parameters: <Object?>[memberId],
        )
        .listen((List<DbRow> rows) {
          final DbRow? row = rows.isEmpty ? null : rows.first;
          MemberGender? gender = MemberGender.fromValue(row?['gender'] as String?);
          if (_hasPending) {
            if (gender == _pending) {
              _hasPending = false;
            } else {
              gender = _pending;
            }
          }
          String? tag = row?['locale'] as String?;
          if (_hasPendingTag) {
            if (tag == _pendingTag) {
              _hasPendingTag = false;
            } else {
              tag = _pendingTag;
            }
          }
          _shownTag = tag;
          final (MemberGender?, Locale) shown = resolve(tag: tag, gender: gender);
          unawaited(_apply(shown.$1, shown.$2));
        }, onError: (Object _) {});
  }

  /// The Egyptian forms and the language shown for an account language [tag] (null: never
  /// chosen) and a member's [gender]: Egyptian Arabic by gender unless the member chose otherwise.
  static (MemberGender?, Locale) resolve({required String? tag, required MemberGender? gender}) {
    final AppLanguage? chosen = AppLanguage.fromTag(tag);
    return (chosen?.form ?? gender, chosen?.locale ?? defaultLocale);
  }

  /// The member set their own gender in "My panel" (saved on the server): applied now, before
  /// the staff list syncs back. A chosen Egyptian form still wins over it.
  Future<void> setOwnGender(String memberId, MemberGender? gender) async {
    if (_memberId == memberId) {
      _pending = gender;
      _hasPending = true;
      final AppLanguage? chosen = AppLanguage.fromTag(_shownTag);
      await _apply(chosen?.form ?? gender, null);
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

  Future<void> _upload(String memberId, String? tag) async {
    final Future<bool> Function(String, String?)? save = saveToAccount;
    if (save == null) {
      return;
    }
    bool ok;
    try {
      ok = await save(memberId, tag);
    } on Object {
      ok = false;
    }
    if (ok) {
      await _write(pendingKey(memberId), '');
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await settings.writeValue(key, value);
    } on Object {
      // Shown all the same; only a restart before the sync would show the older language.
    }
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
