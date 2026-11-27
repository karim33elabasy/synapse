import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';

/// Settings › Calling patients › Name pronunciation: type a name, hear it, fix how it is said with
/// tashkeel and keep the fix for the whole clinic (synced `spoken_words`; it wins over the shipped Egyptian names
/// list). Saving and removing need `tts.words` ([canEdit]); anyone may listen.
class PronunciationScreen extends StatefulWidget {
  const PronunciationScreen({this.canEdit = true, super.key});

  final bool canEdit;

  @override
  State<PronunciationScreen> createState() => _PronunciationScreenState();
}

class _PronunciationScreenState extends State<PronunciationScreen> {
  final TextEditingController _typed = TextEditingController();
  final TextEditingController _spoken = TextEditingController();

  static const SpeakOptions _once = SpeakOptions(repeat: 1, chime: false);

  @override
  void dispose() {
    _typed.dispose();
    _spoken.dispose();
    super.dispose();
  }

  TtsCubit get _cubit => context.read<TtsCubit>();

  Future<void> _listen() async {
    final String name = _typed.text.trim();
    if (name.isEmpty) {
      return;
    }
    final SpokenText? said = await _cubit.preview(name);
    if (!mounted) {
      return;
    }
    if (said != null && _spoken.text.trim().isEmpty) {
      setState(() => _spoken.text = said.spoken);
    }
    if (_cubit.state.status.isReady) {
      await _cubit.speak(name, options: _once);
    }
  }

  Future<void> _save() async {
    await _cubit.saveCorrection(_typed.text, _spoken.text);
    if (mounted) {
      AppToast.show(context, message: TtsStrings.pronSavedToast.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: BlocBuilder<TtsCubit, TtsState>(
        builder: (BuildContext context, TtsState s) {
          final bool ready = s.status.isReady;
          final List<MapEntry<String, String>> saved = s.corrections.entries.toList()
            ..sort(
              (MapEntry<String, String> a, MapEntry<String, String> b) => a.key.compareTo(b.key),
            );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              AppPageHeader(
                leading: const SettingsBackButton(to: AppRoutes.clinicSettings),
                title: TtsStrings.pronTitle.tr(),
                help: TtsStrings.pronunciationInfo.tr(),
              ),
              Text(
                TtsStrings.pronIntro.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              if (!ready)
                Row(
                  children: <Widget>[
                    AppStatusChip(label: TtsStrings.errorNoVoice.tr(), tone: AppTone.warning),
                  ],
                ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    AppTextField(
                      key: const ValueKey<String>('pron_typed'),
                      controller: _typed,
                      label: TtsStrings.pronName.tr(),
                      autofocus: true,
                      onSubmitted: (_) => unawaited(_listen()),
                      onChanged: (_) => setState(_spoken.clear),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        key: const ValueKey<String>('pron_listen'),
                        label: TtsStrings.pronListen.tr(),
                        icon: AppIcons.play,
                        variant: AppButtonVariant.secondary,
                        onPressed: _typed.text.trim().isEmpty ? null : () => unawaited(_listen()),
                      ),
                    ),
                    AppTextField(
                      key: const ValueKey<String>('pron_spoken'),
                      controller: _spoken,
                      label: TtsStrings.pronSpoken.tr(),
                      help: TtsStrings.pronSpokenInfo.tr(),
                      onChanged: (_) => setState(() {}),
                    ),
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: <Widget>[
                        AppButton(
                          key: const ValueKey<String>('pron_listen_fix'),
                          label: TtsStrings.pronListenFix.tr(),
                          icon: AppIcons.play,
                          variant: AppButtonVariant.secondary,
                          onPressed: !ready || _spoken.text.trim().isEmpty
                              ? null
                              : () => unawaited(_cubit.speak(_spoken.text, options: _once)),
                        ),
                        AppButton(
                          key: const ValueKey<String>('pron_save'),
                          label: TtsStrings.pronSave.tr(),
                          onPressed:
                              !widget.canEdit ||
                                  _typed.text.trim().isEmpty ||
                                  _spoken.text.trim().isEmpty
                              ? null
                              : () => unawaited(_save()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AppSection(
                title: TtsStrings.pronList.tr(),
                icon: AppIcons.speech,
                child: saved.isEmpty
                    ? AppEmptyState(icon: AppIcons.speech, title: TtsStrings.pronEmpty.tr())
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (final MapEntry<String, String> e in saved)
                            AppListTile(
                              key: ValueKey<String>('pron_row_${e.key}'),
                              title: e.key,
                              subtitle: Text(
                                e.value,
                                style: context.type.body.copyWith(color: c.textSecondary),
                              ),
                              onPressed: () => setState(() {
                                _typed.text = e.key;
                                _spoken.text = e.value;
                              }),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  AppIconButton(
                                    icon: AppIcons.play,
                                    tooltip: TtsStrings.pronListen.tr(),
                                    onPressed: ready
                                        ? () => unawaited(_cubit.speak(e.value, options: _once))
                                        : null,
                                  ),
                                  if (widget.canEdit)
                                    AppIconButton(
                                      icon: AppIcons.close,
                                      tooltip: TtsStrings.pronRemove.tr(),
                                      onPressed: () => unawaited(_cubit.removeCorrection(e.key)),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
