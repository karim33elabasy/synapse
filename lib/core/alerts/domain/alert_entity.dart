import 'package:equatable/equatable.dart';

/// A short notice for staff, shown in the in-app alerts list and optionally as an
/// operating-system notification. [titleKey] and [bodyKey] are translation keys.
class AlertEntity extends Equatable {
  const AlertEntity({
    required this.id,
    required this.titleKey,
    required this.createdAt,
    this.bodyKey,
    this.isRead = false,
  });

  final String id;
  final String titleKey;
  final String? bodyKey;
  final DateTime createdAt;
  final bool isRead;

  AlertEntity copyWith({bool? isRead}) {
    return AlertEntity(
      id: id,
      titleKey: titleKey,
      bodyKey: bodyKey,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  static final AlertEntity fake = AlertEntity(
    id: 'a1',
    titleKey: 'shell.alerts.test_title',
    bodyKey: 'shell.alerts.test_body',
    createdAt: DateTime.utc(2026, 11, 11, 9),
  );

  @override
  List<Object?> get props => <Object?>[id, titleKey, bodyKey, createdAt, isRead];
}
