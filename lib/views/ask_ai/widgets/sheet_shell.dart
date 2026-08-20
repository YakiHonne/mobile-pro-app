import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../widgets/modal_sheet_container.dart';

Widget aiShell({
  required BuildContext context,
  required ThemeData theme,
  required List<Widget> children,
}) {
  final media = MediaQuery.of(context);
  // The sheet sits above the keyboard rather than behind it: without this the
  // input bar is the first thing the keyboard covers.
  return ReadableColumn(
    alignment: Alignment.bottomCenter,
    child: Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: media.size.height * 0.92 - media.viewInsets.bottom,
        ),
        child: ModalSheetContainer(
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    ),
  );
}
