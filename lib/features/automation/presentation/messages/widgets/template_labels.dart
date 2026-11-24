import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_template_status_chip.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';

/// The words of the Messages tab for codes of the data model.
abstract final class TemplateLabels {
  static String kind(TemplateKind k) => switch (k) {
    TemplateKind.template => AutomationStrings.termTemplate.tr(),
    TemplateKind.session => AutomationStrings.termConversationMessage.tr(),
  };

  static String kindDescription(TemplateKind k) => switch (k) {
    TemplateKind.template => AutomationStrings.msgKindTemplateDesc.tr(),
    TemplateKind.session => AutomationStrings.msgKindSessionDesc.tr(),
  };

  static String category(TemplateCategory? c) => switch (c) {
    TemplateCategory.marketing => AutomationStrings.categoryMarketing.tr(),
    TemplateCategory.utility => AutomationStrings.categoryUtility.tr(),
    TemplateCategory.authentication => AutomationStrings.categoryAuthentication.tr(),
    null => AutomationStrings.categoryService.tr(),
  };

  static String categoryExplanation(TemplateCategory c) => switch (c) {
    TemplateCategory.marketing => AutomationStrings.msgCategoryMarketingDesc.tr(),
    TemplateCategory.utility => AutomationStrings.msgCategoryUtilityDesc.tr(),
    TemplateCategory.authentication => AutomationStrings.msgCategoryAuthenticationDesc.tr(),
  };

  static AppTone categoryTone(TemplateCategory? c) => switch (c) {
    TemplateCategory.marketing => AppTone.warning,
    TemplateCategory.utility => AppTone.info,
    TemplateCategory.authentication => AppTone.neutral,
    null => AppTone.success,
  };

  static String language(String code) => switch (code) {
    'ar' => AutomationStrings.msgLanguageAr.tr(),
    'en' => AutomationStrings.msgLanguageEn.tr(),
    _ => code,
  };

  static AppTemplateStatus status(TemplateStatus s) => AppTemplateStatus.fromCode(s.code);

  /// A price in US dollars from millionths ("0.0264").
  static String usd(int usdMicro) {
    final String s = (usdMicro / 1000000).toStringAsFixed(4);
    return s.replaceFirst(RegExp(r'0{1,2}$'), '');
  }

  /// "About USD 0.0264 a message in EG", or the "price not known" line.
  static String price(TemplatesContext c, TemplateCategory cat) {
    final int? p = c.pricesUsdMicro[cat.code];
    return p == null
        ? AutomationStrings.msgPriceUnknown.tr(args: <String>[c.country])
        : AutomationStrings.msgPriceLine.tr(args: <String>[usd(p), c.country]);
  }

  /// The second line of a row: a version waiting for Meta, a rejection, a pause, or nothing.
  static String? note(MessageTemplateEntity t) {
    final MessageTemplateEntity? newer = t.newerVersion;
    if (newer != null) {
      return switch (newer.status) {
        TemplateStatus.submitted => AutomationStrings.msgNoteNewerUnderReview.tr(
          args: <String>['${newer.version}', '${t.version}'],
        ),
        TemplateStatus.rejected => AutomationStrings.msgNoteNewerRejected.tr(
          args: <String>[
            '${newer.version}',
            newer.statusReason ?? AutomationStrings.msgNoReason.tr(),
          ],
        ),
        _ => AutomationStrings.msgNoteNewerDraft.tr(
          args: <String>['${newer.version}', '${t.version}'],
        ),
      };
    }
    if (t.isSession) {
      return AutomationStrings.msgNoteNoReview.tr();
    }
    return switch (t.status) {
      TemplateStatus.rejected => AutomationStrings.msgNoteRejected.tr(
        args: <String>[t.statusReason ?? AutomationStrings.msgNoReason.tr()],
      ),
      TemplateStatus.paused || TemplateStatus.disabled => t.statusReason,
      _ => null,
    };
  }
}
