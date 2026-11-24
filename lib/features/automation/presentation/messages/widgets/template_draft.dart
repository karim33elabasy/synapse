import 'package:flutter/widgets.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';

/// The message being edited in the sheet: its text fields, choices, buttons and fallbacks. Listeners rebuild on
/// every change (the preview, the fallbacks and the Save button follow what is typed).
class TemplateDraft extends ChangeNotifier {
  TemplateDraft(this.original)
    : kind = original?.kind ?? TemplateKind.template,
      category = original?.category ?? TemplateCategory.utility,
      language = original?.language ?? TemplateRules.languages.first,
      buttons = <TemplateButton>[...?original?.buttons],
      fallbacks = <String, String>{...?original?.variableFallbacks} {
    for (final TextEditingController c in _all) {
      c.addListener(notifyListeners);
    }
  }

  /// Null for a new message.
  final MessageTemplateEntity? original;

  late final TextEditingController nameEn = TextEditingController(text: original?.nameEn ?? '');
  late final TextEditingController nameAr = TextEditingController(text: original?.nameAr ?? '');
  late final TextEditingController descriptionEn = TextEditingController(
    text: original?.descriptionEn ?? '',
  );
  late final TextEditingController descriptionAr = TextEditingController(
    text: original?.descriptionAr ?? '',
  );
  late final TextEditingController header = TextEditingController(text: original?.headerText ?? '');
  late final TextEditingController body = TextEditingController(text: original?.body ?? '');
  late final TextEditingController footer = TextEditingController(text: original?.footer ?? '');

  List<TextEditingController> get _all => <TextEditingController>[
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    header,
    body,
    footer,
  ];

  TemplateKind kind;
  TemplateCategory category;
  String language;
  final List<TemplateButton> buttons;
  final Map<String, String> fallbacks;

  bool _changed = false;

  /// Something differs from what was opened (a new message counts as changed once anything is typed).
  bool get changed => _changed;

  bool get isSession => kind == TemplateKind.session;

  @override
  void notifyListeners() {
    _changed = true;
    super.notifyListeners();
  }

  void setKind(TemplateKind k) {
    kind = k;
    if (k == TemplateKind.session) {
      buttons.removeWhere((TemplateButton b) => b.type != TemplateButtonType.quickReply);
      if (buttons.length > TemplateRules.sessionButtonsMax) {
        buttons.removeRange(TemplateRules.sessionButtonsMax, buttons.length);
      }
    }
    notifyListeners();
  }

  void setCategory(TemplateCategory c) {
    category = c;
    notifyListeners();
  }

  void setLanguage(String l) {
    language = l;
    notifyListeners();
  }

  void addButton() {
    buttons.add(
      TemplateButton(
        type: TemplateButtonType.quickReply,
        text: '',
        key: TemplateRules.newChoiceKey(buttons),
      ),
    );
    notifyListeners();
  }

  void setButton(int i, TemplateButton b) {
    buttons[i] = b.type == TemplateButtonType.quickReply && (b.key ?? '').isEmpty
        ? b.copyWith(key: TemplateRules.newChoiceKey(buttons))
        : b;
    notifyListeners();
  }

  void removeButton(int i) {
    buttons.removeAt(i);
    notifyListeners();
  }

  void setFallback(String variable, String text) {
    fallbacks[variable] = text;
    notifyListeners();
  }

  /// Puts `{{variable}}` at the body's cursor (or at its end).
  void insertVariable(String variable) {
    final String token = '{{$variable}}';
    final TextSelection s = body.selection;
    final String t = body.text;
    final int start = s.isValid ? s.start : t.length;
    final int end = s.isValid ? s.end : t.length;
    body.value = TextEditingValue(
      text: t.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  /// The variables used now, in order.
  List<String> get variables => TemplateRules.variablesOf(
    header: isSession ? null : header.text,
    body: body.text,
    footer: isSession ? null : footer.text,
  );

  SaveTemplateParams params() => SaveTemplateParams(
    id: original?.id,
    kind: kind,
    category: isSession ? null : category,
    language: language,
    nameEn: nameEn.text,
    nameAr: nameAr.text,
    descriptionEn: descriptionEn.text,
    descriptionAr: descriptionAr.text,
    headerText: isSession ? '' : header.text,
    body: body.text,
    footer: isSession ? '' : footer.text,
    buttons: List<TemplateButton>.of(buttons),
    variableFallbacks: Map<String, String>.of(fallbacks),
    departmentId: original?.departmentId,
    subSpecialty: original?.subSpecialty ?? '',
  );

  @override
  void dispose() {
    for (final TextEditingController c in _all) {
      c.dispose();
    }
    super.dispose();
  }
}
