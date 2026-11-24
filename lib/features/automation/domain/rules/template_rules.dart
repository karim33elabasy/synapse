import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/variables.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';

/// Field names of the message editor, for [ValidationFailure.field].
abstract final class TemplateFields {
  static const String name = 'name';
  static const String category = 'category';
  static const String header = 'header';
  static const String body = 'body';
  static const String footer = 'footer';
  static const String buttons = 'buttons';
}

/// What can be done to a message as it stands.
enum TemplateEditMode {
  /// A draft or a rejected template: changed in place (a rejected one is then submitted again).
  inPlace,

  /// Approved, paused or disabled: saving makes the next version, the current one keeps being sent.
  newVersion,

  /// Under Meta's review: nothing can change until Meta answers.
  locked,
}

/// Meta's limits and our rules for messages (research R1, R2, R5). Pure.
abstract final class TemplateRules {
  static const int nameMax = 120;
  static const int descriptionMax = 500;
  static const int headerMax = 60;
  static const int bodyMax = 1024;
  static const int footerMax = 60;
  static const int fallbackMax = 60;
  static const int subSpecialtyMax = 60;

  /// Buttons of a template: up to ten (two links and one call at most).
  static const int templateButtonsMax = 10;
  static const int templateUrlMax = 2;
  static const int templatePhoneMax = 1;
  static const int templateButtonTextMax = 25;

  /// A conversation message: up to three reply buttons of 20 characters.
  static const int sessionButtonsMax = 3;
  static const int sessionButtonTextMax = 20;

  /// The choice key that hands the person to reception (decision 4).
  static const String talkToSomeone = 'talk_to_someone';

  /// Languages a message can be written in (Meta codes).
  static const List<String> languages = <String>['ar', 'en'];

  static final RegExp _variable = RegExp(r'\{\{([a-z_]+)\}\}');
  static final RegExp _phone = RegExp(r'^\+[1-9]\d{6,14}$');

  static bool canView(CurrentMember? m) => m == null || m.can(Permission.automationView);

  static bool canManage(CurrentMember? m) => m == null || m.can(Permission.automationManage);

  static TemplateEditMode editMode(MessageTemplateEntity? t) {
    if (t == null || t.isSession) {
      return TemplateEditMode.inPlace;
    }
    return switch (t.status) {
      TemplateStatus.draft || TemplateStatus.rejected => TemplateEditMode.inPlace,
      TemplateStatus.submitted || TemplateStatus.archived => TemplateEditMode.locked,
      TemplateStatus.approved ||
      TemplateStatus.paused ||
      TemplateStatus.disabled => TemplateEditMode.newVersion,
    };
  }

  /// A template that can go to Meta now: a draft, or a rejected one changed since.
  static bool canSubmit(MessageTemplateEntity t) =>
      !t.isSession && (t.status == TemplateStatus.draft || t.status == TemplateStatus.rejected);

  /// A stable key from the English name (`crown_reminder_3f2a`), unique with the row id's start.
  static String keyFor(String nameEn, String id) {
    String slug = nameEn
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp('_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    if (slug.isEmpty || !RegExp('^[a-z]').hasMatch(slug)) {
      slug = 'message${slug.isEmpty ? '' : '_$slug'}';
    }
    if (slug.length > 30) {
      slug = slug.substring(0, 30).replaceAll(RegExp(r'_$'), '');
    }
    final String tail = id.replaceAll('-', '').toLowerCase();
    return '${slug}_${tail.substring(0, tail.length < 4 ? tail.length : 4)}';
  }

  /// The next free choice key of a new quick reply (`choice_1`, `choice_2`…), so flows can route on it.
  static String newChoiceKey(List<TemplateButton> buttons) {
    final Set<String?> used = <String?>{for (final TemplateButton b in buttons) b.key};
    int n = 1;
    while (used.contains('choice_$n')) {
      n++;
    }
    return 'choice_$n';
  }

  /// The variables of the catalogue used in [text], in order.
  static List<String> variablesIn(String text) => MessageVariables.usedIn(text);

  /// Every variable of a message (header, body, footer).
  static List<String> variablesOf({String? header, required String body, String? footer}) =>
      variablesIn(<String?>[header, body, footer].whereType<String>().join('\n'));

  /// [text] with each `{{variable}}` replaced by its value, else its fallback, else [missing].
  static String render(
    String text,
    Map<String, String> values,
    Map<String, String> fallbacks, {
    String missing = '',
  }) => text.replaceAllMapped(_variable, (Match m) {
    final String k = m.group(1)!;
    final String? v = values[k]?.trim();
    if (v != null && v.isNotEmpty) {
      return v;
    }
    final String? f = fallbacks[k]?.trim();
    return f != null && f.isNotEmpty ? f : missing;
  });

  /// The first broken rule of [p]; null when it can be saved.
  static ValidationFailure? validate(SaveTemplateParams p) {
    if (p.nameEn.trim().isEmpty && p.nameAr.trim().isEmpty) {
      return const ValidationFailure(
        field: TemplateFields.name,
        messageKey: AutomationStrings.msgErrName,
      );
    }
    final bool session = p.kind == TemplateKind.session;
    if (!session && p.category == null) {
      return const ValidationFailure(
        field: TemplateFields.category,
        messageKey: AutomationStrings.msgErrCategory,
      );
    }
    final String body = p.body.trim();
    if (body.isEmpty || body.length > bodyMax) {
      return const ValidationFailure(
        field: TemplateFields.body,
        messageKey: AutomationStrings.msgErrBody,
      );
    }
    final ValidationFailure? unknown = _unknownVariable(<String>[p.headerText, p.body, p.footer]);
    if (unknown != null) {
      return unknown;
    }
    if (!session && (body.startsWith('{{') || body.endsWith('}}'))) {
      return const ValidationFailure(
        field: TemplateFields.body,
        messageKey: AutomationStrings.msgErrVariableEdge,
      );
    }
    if (p.headerText.trim().length > headerMax || variablesIn(p.headerText).length > 1) {
      return const ValidationFailure(
        field: TemplateFields.header,
        messageKey: AutomationStrings.msgErrHeader,
      );
    }
    if (p.footer.trim().length > footerMax || variablesIn(p.footer).isNotEmpty) {
      return const ValidationFailure(
        field: TemplateFields.footer,
        messageKey: AutomationStrings.msgErrFooter,
      );
    }
    return _buttons(p.buttons, session: session);
  }

  static ValidationFailure? _unknownVariable(List<String> texts) {
    for (final String t in texts) {
      for (final String v in variablesIn(t)) {
        if (MessageVariables.byKey(v) == null) {
          return const ValidationFailure(
            field: TemplateFields.body,
            messageKey: AutomationStrings.msgErrUnknownVariable,
          );
        }
      }
    }
    return null;
  }

  static ValidationFailure? _buttons(List<TemplateButton> buttons, {required bool session}) {
    const ValidationFailure bad = ValidationFailure(
      field: TemplateFields.buttons,
      messageKey: AutomationStrings.msgErrButtons,
    );
    final int max = session ? sessionButtonsMax : templateButtonsMax;
    final int textMax = session ? sessionButtonTextMax : templateButtonTextMax;
    if (buttons.length > max) {
      return bad;
    }
    int urls = 0;
    int phones = 0;
    final Set<String> texts = <String>{};
    for (final TemplateButton b in buttons) {
      final String text = b.text.trim();
      if (text.isEmpty || text.length > textMax || !texts.add(text)) {
        return bad;
      }
      switch (b.type) {
        case TemplateButtonType.quickReply:
          break;
        case TemplateButtonType.url:
          urls++;
          final Uri? u = Uri.tryParse((b.url ?? '').trim());
          if (session || u == null || u.scheme != 'https' || u.host.isEmpty) {
            return bad;
          }
        case TemplateButtonType.phone:
          phones++;
          if (session || !_phone.hasMatch((b.phone ?? '').trim())) {
            return bad;
          }
      }
    }
    return urls > templateUrlMax || phones > templatePhoneMax ? bad : null;
  }
}
