import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:phone_numbers_parser/metadata.dart' as pnp_meta;
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// For the patient whose phone is from another country (a Saudi number in an Egyptian clinic, for example).
/// Choosing a country writes the typed number in its international form (`+966 501234567`), so the number is read
/// in that country and stored E.164; everything after the field works as before. A number without a code is read in
/// the branch's country (branches.country, else the clinic's), listed first. Typing + (or 00) also works.
class PhoneCountryButton extends StatelessWidget {
  const PhoneCountryButton({required this.controller, this.onChanged, super.key});

  final TextEditingController controller;

  /// Called with the rewritten text, as if it had been typed.
  final ValueChanged<String>? onChanged;

  /// The countries offered (ISO code, calling code, name key), Egypt and the Gulf first.
  static const List<(String, String, String)> countries = <(String, String, String)>[
    ('EG', '20', PatientsStrings.countryEG),
    ('SA', '966', PatientsStrings.countrySA),
    ('AE', '971', PatientsStrings.countryAE),
    ('KW', '965', PatientsStrings.countryKW),
    ('QA', '974', PatientsStrings.countryQA),
    ('BH', '973', PatientsStrings.countryBH),
    ('OM', '968', PatientsStrings.countryOM),
    ('JO', '962', PatientsStrings.countryJO),
  ];

  /// [text] written with the calling code [code]: digits only, without a leading 0 or 00, and without the
  /// country code when it was already typed. A number already starting with + is replaced by its digits.
  static String withCountry(String text, String code) {
    String digits = SearchNormalizer.westernDigits(text).replaceAll(RegExp('[^0-9]'), '');
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith(code) && digits.length > code.length + 6) {
      digits = digits.substring(code.length);
    }
    digits = digits.replaceFirst(RegExp('^0+'), '');
    return digits.isEmpty ? '+$code ' : '+$code $digits';
  }

  /// Every region the phone check knows (libphonenumber metadata), as (ISO code, calling code): the named
  /// countries above first, then the rest by code (review A item 1).
  static List<(String, String)> get allRegions {
    final Set<String> named = <String>{for (final (String iso, _, _) in countries) iso};
    final List<(String, String)> rest = <(String, String)>[
      for (final MapEntry<pnp.IsoCode, dynamic> e in pnp_meta.metadataByIsoCode.entries)
        if (!named.contains(e.key.name)) (e.key.name, (e.value as dynamic).countryCode as String),
    ]..sort(((String, String) a, (String, String) b) => a.$1.compareTo(b.$1));
    return <(String, String)>[
      for (final (String iso, String code, _) in countries) (iso, code),
      ...rest,
    ];
  }

  /// «السعودية  +966» for a named country, «DE  +49» for the rest.
  static String countryLabel(String iso) {
    for (final (String i, String code) in allRegions) {
      if (i == iso) {
        final String? key = _nameKey(iso);
        return '${key == null ? iso : key.tr()}  +$code';
      }
    }
    return iso;
  }

  static String? _nameKey(String iso) {
    for (final (String i, _, String name) in countries) {
      if (i == iso) {
        return name;
      }
    }
    return null;
  }

  void _pick(String code) {
    final String text = withCountry(controller.text, code);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      key: const ValueKey<String>('phone_country'),
      tooltip: PatientsStrings.phoneCountryTooltip.tr(),
      icon: AppIcons.language,
      onPressed: () async {
        final String? code = await showAppDialog<String>(
          context,
          builder: (BuildContext c) => const _CountryDialog(),
        );
        if (code != null) {
          _pick(code);
        }
      },
    );
  }
}

/// «الرقم من أنهي بلد؟»: the branch's own country on top, then every country, searchable by name, ISO code or
/// calling code.
class _CountryDialog extends StatefulWidget {
  const _CountryDialog();

  @override
  State<_CountryDialog> createState() => _CountryDialogState();
}

class _CountryDialogState extends State<_CountryDialog> {
  final TextEditingController _q = TextEditingController();
  late final List<(String, String)> _all = PhoneCountryButton.allRegions;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String _label(String iso, String code) {
    final String? key = PhoneCountryButton._nameKey(iso);
    final String name = key == null ? iso : key.tr();
    final String shown = iso == PhoneUtil.clinicRegion
        ? PatientsStrings.phoneCountryDefault.tr(args: <String>[name])
        : name;
    return '$shown  +$code';
  }

  @override
  Widget build(BuildContext context) {
    final String q = SearchNormalizer.normalize(_q.text).replaceAll('+', '');
    final String home = PhoneUtil.clinicRegion;
    final List<(String, String)> list =
        <(String, String)>[
          for (final (String iso, String code) in _all)
            if (iso == home) (iso, code),
          for (final (String iso, String code) in _all)
            if (iso != home) (iso, code),
        ].where(((String, String) r) {
          if (q.isEmpty) {
            return true;
          }
          final String? key = PhoneCountryButton._nameKey(r.$1);
          return r.$1.toLowerCase().contains(q) ||
              r.$2.startsWith(q) ||
              (key != null && SearchNormalizer.normalize(key.tr()).contains(q));
        }).toList();
    return AppDialog(
      title: PatientsStrings.phoneCountryTitle.tr(),
      body: SizedBox(
        width: 360,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppTextField(
              key: const ValueKey<String>('phone_country_search'),
              controller: _q,
              autofocus: true,
              hint: PatientsStrings.phoneCountrySearch.tr(),
              onChanged: (_) => setState(() {}),
            ),
            Expanded(
              child: list.isEmpty
                  ? Text(PatientsStrings.phoneCountryNone.tr(), style: context.type.caption)
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (BuildContext c, int i) => AppListTile(
                        key: ValueKey<String>('phone_country_${list[i].$1}'),
                        title: _label(list[i].$1, list[i].$2),
                        onPressed: () => Navigator.of(context).pop(list[i].$2),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
