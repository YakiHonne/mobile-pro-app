import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../../../utils/utils.dart';
import '../../../widgets/profile_picture.dart';

/// People the app already knows by name, or anyone by their npub.
class CommunityPersonSearch extends StatefulWidget {
  const CommunityPersonSearch({
    super.key,
    required this.query,
    required this.excluded,
    required this.onSelected,
  });

  final String query;
  final Set<String> excluded;
  final ValueChanged<Metadata> onSelected;

  @override
  State<CommunityPersonSearch> createState() => _CommunityPersonSearchState();
}

class _CommunityPersonSearchState extends State<CommunityPersonSearch> {
  static const _limit = 8;
  static const double _rowHeight = 48;
  static final _hexKey = RegExp(r'^[0-9a-f]{64}$');

  List<Metadata> _people = const [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  @override
  void didUpdateWidget(CommunityPersonSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) unawaited(_search());
  }

  static String? _pubkeyOf(String query) {
    final value = query.startsWith('nostr:') ? query.substring(6) : query;
    if (_hexKey.hasMatch(value)) return value;
    try {
      final pubkey = value.startsWith('npub1')
          ? Nip19.decodePubkey(value)
          : value.startsWith('nprofile1')
          ? Nip19.decodeShareableEntity(value)['special'] as String? ?? ''
          : '';
      return _hexKey.hasMatch(pubkey) ? pubkey : null;
    } catch (_) {
      return null;
    }
  }

  Future<List<Metadata>> _find(String query) async {
    final pubkey = _pubkeyOf(query);
    if (pubkey != null) {
      return [
        await metadataCubit.getFutureMetadata(pubkey) ??
            Metadata.empty(pubkey: pubkey),
      ];
    }
    return [
      ...await metadataCubit.searchCacheMetadatasFromContactList(query),
      ...await metadataCubit.searchCacheMetadatas(query),
    ];
  }

  Future<void> _search() async {
    final request = ++_request;
    var found = const <Metadata>[];
    try {
      found = await _find(widget.query.toLowerCase());
    } catch (e) {
      lg.i('CommunityPersonSearch: ${e.runtimeType}');
    }
    if (!mounted || request != _request) return;
    final byPubkey = <String, Metadata>{};
    for (final person in found) {
      byPubkey.putIfAbsent(person.pubkey, () => person);
    }
    setState(() => _people = byPubkey.values.toList());
  }

  @override
  Widget build(BuildContext context) {
    final people = _people
        .where((person) => !widget.excluded.contains(person.pubkey))
        .take(_limit)
        .toList();
    if (people.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final rowHeight = MediaQuery.textScalerOf(context).scale(_rowHeight);

    return Container(
      constraints: BoxConstraints(maxHeight: rowHeight * 3.5),
      margin: const EdgeInsets.only(top: kDefaultPadding / 2),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemExtent: rowHeight,
          itemCount: people.length,
          itemBuilder: (context, index) {
            final person = people[index];
            return InkWell(
              onTap: () => widget.onSelected(person),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  spacing: 10,
                  children: [
                    IgnorePointer(
                      child: ProfilePicture2(
                        size: 30,
                        image: person.picture,
                        pubkey: person.pubkey,
                        padding: 0,
                        strokeWidth: 0,
                        strokeColor: kTransparent,
                        onClicked: () {},
                      ),
                    ),
                    Expanded(
                      child: Text(
                        person.getName(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
