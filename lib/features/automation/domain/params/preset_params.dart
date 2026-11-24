import 'package:equatable/equatable.dart';

/// **Save as preset** on a flow: the library key (a known key gets its next version) and optional names.
class SavePresetParams extends Equatable {
  const SavePresetParams({
    required this.flowId,
    required this.key,
    this.nameEn = '',
    this.nameAr = '',
  });

  final String flowId;
  final String key;
  final String nameEn;
  final String nameAr;

  @override
  List<Object?> get props => <Object?>[flowId, key, nameEn, nameAr];
}
