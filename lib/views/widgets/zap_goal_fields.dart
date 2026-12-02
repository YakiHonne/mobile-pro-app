import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../common/nostr_features/zap_goals.dart';
import '../../utils/utils.dart';
import '../pricing/pricing_screen.dart';
import 'app_icon.dart';
import 'custom_icon_buttons.dart';
import 'dotted_container.dart';
import 'modal_sheet_container.dart';

class ZapGoalFields extends StatelessWidget {
  const ZapGoalFields({
    super.key,
    required this.pubkey,
    required this.amount,
    required this.description,
    required this.endDate,
  });

  final String pubkey;
  final TextEditingController amount;
  final TextEditingController description;
  final ValueNotifier<DateTime?> endDate;

  static ZapGoalDraft? read(
    TextEditingController amount,
    TextEditingController description,
    DateTime? date,
  ) {
    final sats = BigInt.tryParse(amount.text);
    final title = description.text.trim();
    if (sats == null ||
        sats <= BigInt.zero ||
        title.isEmpty ||
        (date != null && !date.isAfter(DateTime.now()))) {
      return null;
    }
    return ZapGoalDraft(sats, title, date);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: strings.zapGoalAmount,
            suffixText: strings.sats,
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        TextField(
          controller: description,
          decoration: InputDecoration(labelText: strings.zapGoalDescription),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        ValueListenableBuilder<DateTime?>(
          valueListenable: endDate,
          builder: (context, date, _) => Row(
            children: [
              Flexible(
                child: OutlinedButton.icon(
                  icon: const AppIcon(
                    FeatureIcons.calendar,
                    size: kDefaultPadding,
                  ),
                  label: Text(
                    date == null
                        ? strings.zapGoalEndDate
                        : MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(date),
                  ),
                  onPressed: () => _pickDate(context, date),
                ),
              ),
              if (date != null)
                CustomIconButtonWithTooltip(
                  message: strings.clearDate.capitalizeFirst(),
                  onClicked: () => endDate.value = null,
                  icon: FeatureIcons.closeRaw,
                  size: kDefaultPadding,
                  backgroundColor: kTransparent,
                ),
            ],
          ),
        ),
        StreamBuilder(
          stream: subscriptionCubit.stream,
          builder: (context, _) => ListenableBuilder(
            listenable: amount,
            builder: (context, _) {
              final value = BigInt.tryParse(amount.text) ?? BigInt.zero;
              if (ZapGoals.canCreate(value, pubkey)) {
                return const SizedBox.shrink();
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.zapGoalUpgrade),
                  TextButton(
                    onPressed: () async {
                      await Navigator.of(context).push(PricingScreen.route());
                      await subscriptionCubit.refreshStatus();
                    },
                    child: Text(strings.usage_upgrade),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context, DateTime? date) async {
    final title = context.t.zapGoalEndDate;
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: kTransparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ReadableColumn(
        alignment: Alignment.bottomCenter,
        child: ModalSheetContainer(
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ModalBottomSheetAppbar(title: title, isBack: false),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2,
                  ),
                  child: CalendarDatePicker(
                    firstDate: today,
                    lastDate: DateTime(today.year + 100, 12, 31),
                    initialDate: date != null && !date.isBefore(today)
                        ? DateUtils.dateOnly(date)
                        : today,
                    onDateChanged: (picked) =>
                        Navigator.pop(sheetContext, picked),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      endDate.value = DateTime(
        picked.year,
        picked.month,
        picked.day,
        23,
        59,
        59,
      );
    }
  }
}

String formatZapGoalSats(ZapGoal goal, NumberFormat format) {
  final sats = goal.satsText;
  final value = int.tryParse(sats);
  return value == null ? sats : format.format(value);
}
