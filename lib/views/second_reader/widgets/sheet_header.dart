import 'package:flutter/material.dart';

import '../../../utils/utils.dart';

class SecondReaderSheetHeader extends StatelessWidget {
  const SecondReaderSheetHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 2,
        kDefaultPadding / 2,
        kDefaultPadding / 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  t.second_reader_choose,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
