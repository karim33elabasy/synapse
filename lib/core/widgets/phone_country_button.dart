import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// For the rare patient whose phone is from another country (a Saudi number in an Egyptian clinic, for
/// example). Choosing a country writes the typed number in its international form (`+966 501234567`), so the
/// number is read in that country; everything after the field works as before. The clinic's own country is
/// the default and is not listed. Any other country: type the number starting with + (or 00).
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

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String?>(
      key: const ValueKey<String>('phone_country'),
      tooltip: PatientsStrings.phoneCountryTooltip.tr(),
      icon: const Icon(AppIcons.language, size: 18),
      onSelected: (String? code) {
        if (code == null) {
          return;
        }
        final String text = withCountry(controller.text, code);
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        onChanged?.call(text);
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String?>>[
        for (final (String iso, String code, String name) in countries)
          if (iso != PhoneUtil.clinicRegion)
            PopupMenuItem<String?>(
              key: ValueKey<String>('phone_country_$iso'),
              value: code,
              child: Text('${name.tr()}  +$code'),
            ),
        const PopupMenuDivider(),
        PopupMenuItem<String?>(
          enabled: false,
          value: null,
          child: Text(PatientsStrings.phoneCountryOther.tr()),
        ),
      ],
    );
  }
}
