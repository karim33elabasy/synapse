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
    this.titleArgs = const <String>[],
    this.bodyArgs = const <String>[],
    this.route,
  });

  final String id;
  final String titleKey;
  final String? bodyKey;
  final DateTime createdAt;
  final bool isRead;

  /// The values of the `{}` in the title and the body ("The day closed at {}: net {}").
  final List<String> titleArgs;
  final List<String> bodyArgs;

  /// Where the alert takes the person when they press it (null: it only informs).
  final String? route;

  AlertEntity copyWith({bool? isRead}) {
    return AlertEntity(
      id: id,
      titleKey: titleKey,
      bodyKey: bodyKey,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      titleArgs: titleArgs,
      bodyArgs: bodyArgs,
      route: route,
    );
  }

  static final AlertEntity fake = AlertEntity(
    id: 'a1',
    titleKey: 'shell.alerts.test_title',
    bodyKey: 'shell.alerts.test_body',
    createdAt: DateTime.utc(2026, 11, 11, 9),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    titleKey,
    bodyKey,
    createdAt,
    isRead,
    titleArgs,
    bodyArgs,
    route,
  ];
}
