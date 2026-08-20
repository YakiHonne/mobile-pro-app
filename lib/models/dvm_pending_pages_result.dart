import 'dart:convert';

import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../utils/utils.dart';
import 'detailed_note_model.dart';

class DvmPendingPagesResult {
  DvmPendingPagesResult({required this.rev, required this.pending});

  factory DvmPendingPagesResult.fromJson(String str) =>
      DvmPendingPagesResult.fromMap(jsonDecode(str));

  factory DvmPendingPagesResult.fromMap(Map<String, dynamic> json) =>
      DvmPendingPagesResult(
        rev: json['rev'] as int? ?? 0,
        pending: json['pending'] != null
            ? List<DvmPendingItem>.from(
                json['pending'].map(
                  (x) => DvmPendingItem.fromMap(x as Map<String, dynamic>),
                ),
              )
            : [],
      );

  final int rev;
  final List<DvmPendingItem> pending;
}

class DvmPendingItem {
  DvmPendingItem({
    required this.jobType,
    required this.jobId,
    required this.status,
    required this.scheduledAt,
    required this.noteId,
    required this.notePreview,
    required this.relays,
  });

  factory DvmPendingItem.fromMap(Map<String, dynamic> json) => DvmPendingItem(
    jobType: json['jobType'] as String? ?? 'note',
    jobId: json['jobId'] as String? ?? '',
    status: json['status'] as String? ?? '',
    scheduledAt: json['scheduledAt'] as int? ?? 0,
    noteId: json['noteId'] as String? ?? '',
    notePreview: DvmNotePreview.fromMap(
      json['notePreview'] as Map<String, dynamic>? ?? {},
    ),
    relays: json['relays'] != null ? List<String>.from(json['relays']) : [],
  );

  final String jobType;
  final String jobId;
  final String status;
  final int scheduledAt;
  final String noteId;
  final DvmNotePreview notePreview;
  final List<String> relays;

  DateTime get scheduledDateTime =>
      DateTime.fromMillisecondsSinceEpoch(scheduledAt * 1000);

  DetailedNoteModel toDetailedNoteModel() {
    final event = Event.withoutSignature(
      pubkey: currentSigner!.getPublicKey(),
      kind: EventKind.TEXT_NOTE,
      tags: notePreview.tags,
      content: notePreview.content,
      createdAt: scheduledAt,
    );
    event.id = noteId.isNotEmpty ? noteId : event.id;
    return DetailedNoteModel.fromEvent(event);
  }
}

class DvmNotePreview {
  DvmNotePreview({required this.content, required this.tags});

  factory DvmNotePreview.fromMap(Map<String, dynamic> json) => DvmNotePreview(
    content: json['content'] as String? ?? '',
    tags: json['tags'] != null
        ? List<List<String>>.from(
            json['tags'].map(
              (x) => List<String>.from(x.map((y) => y.toString())),
            ),
          )
        : [],
  );

  final String content;
  final List<List<String>> tags;
}
