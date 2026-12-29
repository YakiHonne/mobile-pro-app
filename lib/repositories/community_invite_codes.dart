import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../utils/event_authenticity.dart';
import 'creator_communities_repository.dart';

enum InviteCodesStatus { sent, failed, signInNeeded, stopped }

class InviteCodesResult {
  const InviteCodesResult(this.status, {this.event, this.answer});

  final InviteCodesStatus status;

  /// What the relay accepted, for our API.
  final Event? event;

  /// Why sending failed.
  final GroupSendResult? answer;
}

/// Makes invite codes for subscribers. They let someone in without paying:
/// never shown, logged or saved.
class CommunityInviteCodes {
  List<String> _codes = const [];

  /// Sent without an answer, so the relay may have them.
  bool _mayBeSent = false;

  Future<InviteCodesResult> send(
    CreatorCommunitiesRepository repository,
    GroupId groupId, {
    required int count,
    required String account,
    required bool Function() isActive,
  }) async {
    if (_mayBeSent) {
      final found = await _find(repository, groupId, account);
      if (found != null) return found;
    } else if (_codes.length != count) {
      _codes = List.generate(
        count,
        (_) => generate64RandomHexChars().substring(0, 16),
      );
    }
    if (!isActive()) return const InviteCodesResult(InviteCodesStatus.stopped);
    final sent = await repository.relays.send(
      Nip29Builder.createInvites(
        groupId,
        _codes,
        tracker: repository.relays.tracker,
      ),
    );
    if (sent.isAccepted) return _done(sent.event!);
    // Without an event it never left the phone.
    _mayBeSent =
        _mayBeSent ||
        (sent.status == GroupSendStatus.timeout && sent.event != null);
    return InviteCodesResult(InviteCodesStatus.failed, answer: sent);
  }

  InviteCodesResult _done(Event event) {
    _codes = const [];
    _mayBeSent = false;
    return InviteCodesResult(InviteCodesStatus.sent, event: event);
  }

  /// Null when the relay does not have them.
  Future<InviteCodesResult?> _find(
    CreatorCommunitiesRepository repository,
    GroupId groupId,
    String account,
  ) async {
    final answer = await repository.relays.query(groupId, [
      Filter(kinds: [EventKind.GROUP_CREATE_INVITE], authors: [account]),
    ]);
    final found = answer.events.where((event) {
      final sent = {
        for (final tag in event.tags)
          if (tag.length > 1 && tag[0] == 'code') tag[1],
      };
      return event.pubkey == account &&
          sent.length == _codes.length &&
          sent.containsAll(_codes) &&
          isAuthentic(event);
    }).firstOrNull;
    if (found != null) return _done(found);
    if (answer.isLocked || repository.isSignInMissing(groupId)) {
      return const InviteCodesResult(InviteCodesStatus.signInNeeded);
    }
    return answer.isComplete
        ? null
        : const InviteCodesResult(InviteCodesStatus.stopped);
  }
}
