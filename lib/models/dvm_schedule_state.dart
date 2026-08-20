import 'dart:convert';

class DvmScheduleState {
  DvmScheduleState({required this.rev, required this.pendingPages});

  factory DvmScheduleState.fromJson(String str) =>
      DvmScheduleState.fromMap(jsonDecode(str));

  factory DvmScheduleState.fromMap(Map<String, dynamic> json) =>
      DvmScheduleState(
        rev: json['rev'] as int? ?? 0,
        pendingPages: json['pending_pages'] != null
            ? List<DvmPendingPage>.from(
                json['pending_pages'].map(
                  (x) => DvmPendingPage.fromMap(x as Map<String, dynamic>),
                ),
              )
            : [],
      );

  final int rev;
  final List<DvmPendingPage> pendingPages;
}

class DvmPendingPage {
  DvmPendingPage({required this.d});

  factory DvmPendingPage.fromMap(Map<String, dynamic> json) =>
      DvmPendingPage(d: json['d'] as String? ?? '');

  final String d;
}
