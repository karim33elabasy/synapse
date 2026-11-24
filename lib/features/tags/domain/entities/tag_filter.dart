import 'package:equatable/equatable.dart';

/// People by their tags (FR-036): has all of [all], has at least one of [any], has none of
/// [none]. Ids are stored tag ids or computed ones (`rule:<key>`). An empty part is ignored.
class TagFilter extends Equatable {
  const TagFilter({
    this.all = const <String>{},
    this.any = const <String>{},
    this.none = const <String>{},
  });

  static const TagFilter empty = TagFilter();

  final Set<String> all;
  final Set<String> any;
  final Set<String> none;

  bool get isEmpty => all.isEmpty && any.isEmpty && none.isEmpty;

  /// How many of the three parts are on.
  int get activeCount =>
      (all.isNotEmpty ? 1 : 0) + (any.isNotEmpty ? 1 : 0) + (none.isNotEmpty ? 1 : 0);

  /// Every tag the filter names.
  Set<String> get ids => <String>{...all, ...any, ...none};

  TagFilter copyWith({Set<String>? all, Set<String>? any, Set<String>? none}) =>
      TagFilter(all: all ?? this.all, any: any ?? this.any, none: none ?? this.none);

  /// Without [id] in any part.
  TagFilter without(String id) => TagFilter(
    all: <String>{...all}..remove(id),
    any: <String>{...any}..remove(id),
    none: <String>{...none}..remove(id),
  );

  static List<String> _sorted(Set<String> s) => s.toList()..sort();

  Map<String, Object?> toJson() => <String, Object?>{
    if (all.isNotEmpty) 'all': _sorted(all),
    if (any.isNotEmpty) 'any': _sorted(any),
    if (none.isNotEmpty) 'none': _sorted(none),
  };

  static Set<String> _ids(Object? v) => <String>{if (v is List) ...v.whereType<String>()};

  static TagFilter fromJson(Object? j) {
    if (j is! Map) {
      return empty;
    }
    return TagFilter(all: _ids(j['all']), any: _ids(j['any']), none: _ids(j['none']));
  }

  @override
  List<Object?> get props => <Object?>[
    _sorted(all).join(','),
    _sorted(any).join(','),
    _sorted(none).join(','),
  ];
}
