import 'package:synapse/features/automation/domain/entities/message_template.dart';

/// A new message, a change to a draft or rejected one, or a new version of an approved one (research R2: the
/// approved version keeps being sent until the new one is approved).
class SaveTemplateParams {
  const SaveTemplateParams({
    required this.kind,
    required this.language,
    required this.body,
    this.id,
    this.category,
    this.nameEn = '',
    this.nameAr = '',
    this.descriptionEn = '',
    this.descriptionAr = '',
    this.headerText = '',
    this.footer = '',
    this.buttons = const <TemplateButton>[],
    this.variableFallbacks = const <String, String>{},
    this.departmentId,
    this.subSpecialty = '',
  });

  /// Null adds a new message.
  final String? id;
  final TemplateKind kind;
  final TemplateCategory? category;
  final String language;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final String headerText;
  final String body;
  final String footer;
  final List<TemplateButton> buttons;
  final Map<String, String> variableFallbacks;
  final String? departmentId;
  final String subSpecialty;
}
