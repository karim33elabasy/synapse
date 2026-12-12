import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// The list tabs: who waits for a reply, everyone, the ones I answered last, or the ones whose last
/// message of ours was not delivered.
enum InboxTab { waiting, all, mine, notDelivered }

/// Where the conversation came from.
enum InboxSource { any, ad, direct }

/// Leads (no booking or visit yet) or patients; a conversation nobody is linked to is neither.
enum InboxPeople { all, leads, patients }

/// What the conversation list shows (tab, search, the filter sheet) and how many rows.
class InboxFilter extends Equatable {
  const InboxFilter({
    this.tab = InboxTab.waiting,
    this.search = '',
    this.temperatures = const <InboxTemperature>{},
    this.tagIds = const <String>{},
    this.source = InboxSource.any,
    this.waStates = const <WaState>{},
    this.noPersonOnly = false,
    this.people = InboxPeople.all,
    this.channels = const <InboxChannel>{},
    this.unreadOnly = false,
  });

  /// Rows per page; the list asks for one more page on scroll.
  static const int pageSize = 50;

  final InboxTab tab;

  /// Name, number or a word of the last message.
  final String search;
  final Set<InboxTemperature> temperatures;

  /// Has any of these tags.
  final Set<String> tagIds;
  final InboxSource source;
  final Set<WaState> waStates;

  /// Only conversations whose number has no person yet.
  final bool noPersonOnly;
  final InboxPeople people;

  /// Only these channels (WhatsApp, Messenger, Instagram); empty = all.
  final Set<InboxChannel> channels;

  /// Only conversations with messages nobody read yet.
  final bool unreadOnly;

  /// How many filters of the sheet are on (the tab and the search are not counted).
  int get activeCount =>
      (temperatures.isEmpty ? 0 : 1) +
      (tagIds.isEmpty ? 0 : 1) +
      (source == InboxSource.any ? 0 : 1) +
      (waStates.isEmpty ? 0 : 1) +
      (noPersonOnly ? 1 : 0) +
      (people == InboxPeople.all ? 0 : 1) +
      (channels.isEmpty ? 0 : 1) +
      (unreadOnly ? 1 : 0);

  bool get isNarrowed => activeCount > 0 || search.trim().isNotEmpty;

  InboxFilter copyWith({
    InboxTab? tab,
    String? search,
    Set<InboxTemperature>? temperatures,
    Set<String>? tagIds,
    InboxSource? source,
    Set<WaState>? waStates,
    bool? noPersonOnly,
    InboxPeople? people,
    Set<InboxChannel>? channels,
    bool? unreadOnly,
  }) => InboxFilter(
    tab: tab ?? this.tab,
    search: search ?? this.search,
    temperatures: temperatures ?? this.temperatures,
    tagIds: tagIds ?? this.tagIds,
    source: source ?? this.source,
    waStates: waStates ?? this.waStates,
    noPersonOnly: noPersonOnly ?? this.noPersonOnly,
    people: people ?? this.people,
    channels: channels ?? this.channels,
    unreadOnly: unreadOnly ?? this.unreadOnly,
  );

  /// The same tab and search with the sheet's filters cleared.
  InboxFilter cleared() => InboxFilter(tab: tab, search: search);

  @override
  List<Object?> get props => <Object?>[
    tab,
    search,
    temperatures,
    tagIds,
    source,
    waStates,
    noPersonOnly,
    people,
    channels,
    unreadOnly,
  ];
}

/// Where a page of the list ends (keyset paging): the row's sort key and id. The live list shows
/// every row from the top down to this one, so rows that move never shift the page under the
/// pointer and a new row simply appears at the top.
class InboxCursor extends Equatable {
  const InboxCursor({required this.sortKey, required this.id});

  /// The sort column as stored (`last_message_at`, or `waiting_since` on the Waiting tab).
  final String sortKey;
  final String id;

  @override
  List<Object?> get props => <Object?>[sortKey, id];
}
