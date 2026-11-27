import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_person_tile.dart';
import 'package:synapse/core/widgets/app_pin_field.dart';
import 'package:synapse/core/widgets/app_pin_pad.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_shortcut.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Buttons, fields, choices and chips, each in its states.
class InputSections extends StatefulWidget {
  const InputSections({super.key});

  @override
  State<InputSections> createState() => _InputSectionsState();
}

class _InputSectionsState extends State<InputSections> {
  String _choice = 'a';

  @override
  Widget build(BuildContext context) {
    final String normal = GalleryStrings.normal.tr();
    final String disabled = GalleryStrings.disabled.tr();
    final String loading = GalleryStrings.loading.tr();
    void noop() {}
    return Column(
      children: <Widget>[
        GallerySection(
          title: GalleryStrings.buttons.tr(),
          child: Wrap(
            spacing: AppSizes.s16,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              for (final AppButtonVariant v in AppButtonVariant.values) ...<Widget>[
                GalleryExample(
                  label: '${v.name} · $normal',
                  child: AppButton(label: PatientsStrings.save.tr(), variant: v, onPressed: noop),
                ),
                GalleryExample(
                  label: '${v.name} · $disabled',
                  child: AppButton(label: PatientsStrings.save.tr(), variant: v, onPressed: null),
                ),
                GalleryExample(
                  label: '${v.name} · $loading',
                  child: AppButton(
                    label: PatientsStrings.save.tr(),
                    variant: v,
                    isLoading: true,
                    onPressed: noop,
                  ),
                ),
              ],
              GalleryExample(
                label: 'lg + icon + shortcut',
                child: AppButton(
                  label: PatientsStrings.newPatient.tr(),
                  icon: AppIcons.add,
                  shortcutHint: 'F2',
                  size: AppButtonSize.lg,
                  onPressed: noop,
                ),
              ),
              GalleryExample(
                label: 'icon button',
                child: AppIconButton(icon: AppIcons.bell, tooltip: 'Bell', onPressed: noop),
              ),
              const GalleryExample(label: 'shortcut', child: AppShortcut('Ctrl K')),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.inputs.tr(),
          child: Wrap(
            spacing: AppSizes.s16,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              SizedBox(
                width: 320,
                child: AppTextField(
                  label: PatientsStrings.nameLabel.tr(),
                  hint: PatientsStrings.nameHint.tr(),
                  help: PatientsStrings.phoneHelp.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: AppTextField(
                  label: PatientsStrings.phoneLabel.tr(),
                  kind: AppTextFieldKind.phone,
                  errorText: PatientsStrings.vPhoneInvalid.tr(args: <String>['0100 1234 567']),
                ),
              ),
              SizedBox(
                width: 320,
                child: AppTextField(
                  label: disabled,
                  enabled: false,
                  optionalTag: PatientsStrings.optional.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: AppTextField(
                  kind: AppTextFieldKind.search,
                  placeholder: PatientsStrings.searchPlaceholder.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: AppTextField(
                  label: PatientsStrings.fieldNotes.tr(),
                  kind: AppTextFieldKind.multiline,
                ),
              ),
              SizedBox(
                width: 320,
                child: AppTextField(
                  label: AuthStrings.fieldsSignInName.tr(),
                  hint: AuthStrings.fieldsSignInNameHint.tr(),
                  ltr: true,
                ),
              ),
              SizedBox(
                width: 320,
                child: AppPasswordField(
                  label: AuthStrings.fieldsPassword.tr(),
                  showLabel: AuthStrings.fieldsShowPassword.tr(),
                  hideLabel: AuthStrings.fieldsHidePassword.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: AppPasswordField(
                  label: AuthStrings.fieldsPassword.tr(),
                  showLabel: AuthStrings.fieldsShowPassword.tr(),
                  hideLabel: AuthStrings.fieldsHidePassword.tr(),
                  errorText: AuthStrings.passwordTooShort.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: Column(
                  children: <Widget>[
                    AppInfoRow(label: DevicesStrings.fieldsPcName.tr(), value: 'Reception 1'),
                    AppInfoRow(
                      label: DevicesStrings.fieldsPcCode.tr(),
                      value: 'MN-A',
                      ltrValue: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: AuthStrings.pinLabel.tr(),
          child: Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s24,
            children: <Widget>[
              GalleryExample(
                label: '${GalleryStrings.normal.tr()} · 0',
                child: AppPinField(value: '', onChanged: (_) {}, autofocus: false),
              ),
              GalleryExample(
                label: '${GalleryStrings.normal.tr()} · 4',
                child: AppPinField(value: '2580', onChanged: (_) {}, autofocus: false),
              ),
              GalleryExample(
                label: GalleryStrings.errorTitle.tr(),
                child: AppPinField(
                  value: '',
                  onChanged: (_) {},
                  autofocus: false,
                  errorText: AuthStrings.pinNotSet.tr(),
                ),
              ),
              GalleryExample(
                label: AuthStrings.lockSignInAgain.tr(),
                child: AppPinField(value: '', onChanged: (_) {}, autofocus: false, blocked: true),
              ),
              GalleryExample(
                label: GalleryStrings.disabled.tr(),
                child: AppPinField(value: '', onChanged: (_) {}, autofocus: false, enabled: false),
              ),
              GalleryExample(
                label: GalleryStrings.normal.tr(),
                child: AppPinPad(
                  onDigit: (_) {},
                  onBackspace: noop,
                  onSubmit: noop,
                  backspaceLabel: AuthStrings.pinBackspace.tr(),
                  submitLabel: AuthStrings.lockUnlock.tr(),
                ),
              ),
              SizedBox(
                width: 320,
                child: Column(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppPersonTile(
                      name: GalleryStrings.sampleName.tr(),
                      roleLabel: AuthStrings.rolesReceptionist.tr(),
                      onPressed: noop,
                    ),
                    AppPersonTile(
                      name: GalleryStrings.sampleName.tr(),
                      roleLabel: AuthStrings.rolesOwner.tr(),
                      selected: true,
                      onPressed: noop,
                    ),
                    AppPersonTile(
                      name: GalleryStrings.sampleName.tr(),
                      blockedLabel: AuthStrings.lockSignInAgain.tr(),
                      onPressed: noop,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.selection.tr(),
          child: AppSegmented<String>(
            value: _choice,
            onChanged: (String v) => setState(() => _choice = v),
            segments: const <AppSegment<String>>[
              AppSegment<String>(value: 'a', label: 'A'),
              AppSegment<String>(value: 'b', label: 'B'),
              AppSegment<String>(value: 'c', label: 'C'),
            ],
          ),
        ),
        // The info icon beside a setting: on its own, and after the label of a field and a tick box.
        GallerySection(
          title: CommonStrings.infoOpen.tr(),
          child: Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppInfoTip(
                title: SettingsStrings.idleTitle.tr(),
                body: SettingsStrings.infoIdle.tr(),
              ),
              AppInfoLabel(
                label: SettingsStrings.regionCurrency.tr(),
                help: SettingsStrings.infoCurrency.tr(),
              ),
              AppCheckbox(
                value: true,
                label: SettingsStrings.visitAskNext.tr(),
                help: SettingsStrings.infoAskNext.tr(),
                onChanged: (_) {},
              ),
              SizedBox(
                width: 280,
                child: AppTextField(
                  label: SettingsStrings.idleLabel.tr(),
                  help: SettingsStrings.infoIdle.tr(),
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.chips.tr(),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppChip(label: normal, onPressed: noop),
              AppChip(label: normal, selected: true, onPressed: noop),
              for (final AppTone tone in AppTone.values)
                AppStatusChip(label: tone.name, tone: tone, icon: AppIcons.info),
            ],
          ),
        ),
      ],
    );
  }
}
