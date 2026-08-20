import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/yakipro_plans_model.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';

const _kIntervals = ['weekly', 'monthly', '3-months', '6-months', 'yearly'];

String _intervalLabel(BuildContext context, String interval) {
  switch (interval) {
    case 'weekly':
      return context.t.plans_interval_week;
    case 'monthly':
      return context.t.plans_interval_month;
    case '3-months':
      return context.t.plans_interval_3_months;
    case '6-months':
      return context.t.plans_interval_6_months;
    case 'yearly':
      return context.t.plans_interval_year;
    default:
      return interval;
  }
}

class PlansPricingSection extends StatefulWidget {
  const PlansPricingSection({
    super.key,
    required this.title,
    required this.currency,
    required this.prices,
    required this.onAdd,
    required this.onRemoveLocal,
    required this.onDelete,
  });

  final String title;
  final String currency;
  final List<YakiProPrice> prices;
  final ValueChanged<YakiProPrice> onAdd;
  final ValueChanged<int> onRemoveLocal;
  final Future<void> Function(String priceId)? onDelete;

  @override
  State<PlansPricingSection> createState() => _PlansPricingSectionState();
}

class _PlansPricingSectionState extends State<PlansPricingSection> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  String _interval = 'monthly';
  bool _formExpanded = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  void _add() {
    final name = _nameCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (name.isEmpty || amount <= 0) return;
    final discount = ((double.tryParse(_discountCtrl.text.trim()) ?? 0).clamp(
      0.0,
      100.0,
    )).toDouble();
    widget.onAdd(
      YakiProPrice(
        name: name,
        amount: amount,
        interval: _interval,
        currency: widget.currency,
        discount: discount,
      ),
    );
    _nameCtrl.clear();
    _amountCtrl.clear();
    _discountCtrl.clear();
    setState(() {
      _interval = 'monthly';
      _formExpanded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: kDefaultPadding / 2),
        _SectionHeader(
          title: widget.title,
          currency: widget.currency,
          formExpanded: _formExpanded,
          canAdd: widget.prices.isEmpty,
          onToggleForm: () => setState(() => _formExpanded = !_formExpanded),
        ),
        if (_formExpanded) ...[
          _AddForm(
            nameCtrl: _nameCtrl,
            amountCtrl: _amountCtrl,
            discountCtrl: _discountCtrl,
            interval: _interval,
            onIntervalChanged: (v) =>
                setState(() => _interval = v ?? 'monthly'),
            onAdd: _add,
          ),
        ],
        if (widget.prices.isNotEmpty) ...[
          if (context.isTablet)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding,
                vertical: kDefaultPadding / 2,
              ),
              child: Wrap(
                spacing: kDefaultPadding / 2,
                runSpacing: kDefaultPadding / 2,
                children: [
                  for (var i = 0; i < widget.prices.length; i++)
                    PlansPriceCard(
                      price: widget.prices[i],
                      currencyLabel: widget.currency,
                      onDelete: widget.prices[i].id == null
                          ? () => widget.onRemoveLocal(i)
                          : (widget.onDelete != null
                                ? () => _confirmDelete(
                                    context,
                                    widget.prices[i].id!,
                                  )
                                : null),
                    ),
                ],
              ),
            )
          else
            SizedBox(
              height: 130,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding,
                  vertical: kDefaultPadding / 2,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: widget.prices.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: kDefaultPadding / 2),
                itemBuilder: (context, i) => PlansPriceCard(
                  price: widget.prices[i],
                  currencyLabel: widget.currency,
                  fillHeight: true,
                  onDelete: widget.prices[i].id == null
                      ? () => widget.onRemoveLocal(i)
                      : (widget.onDelete != null
                            ? () =>
                                  _confirmDelete(context, widget.prices[i].id!)
                            : null),
                ),
              ),
            ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: kDefaultPadding * 1.5,
            ),
            child: Center(
              child: Text(
                context.t.plans_no_tiers,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _confirmDelete(BuildContext context, String priceId) {
    showCupertinoCustomDialogue(
      context: context,
      title: context.t.plans_delete_title,
      description: context.t.plans_delete_desc,
      buttonText: context.t.plans_delete_confirm,
      buttonTextColor: Colors.red,
      onClicked: () {
        Navigator.of(context).pop();
        widget.onDelete?.call(priceId);
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.currency,
    required this.formExpanded,
    required this.canAdd,
    required this.onToggleForm,
  });

  final String title;
  final String currency;
  final bool formExpanded;
  final bool canAdd;
  final VoidCallback onToggleForm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: kDefaultPadding / 2 - 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2 - 2,
                    vertical: kDefaultPadding / 4 - 3,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor, width: 0.5),
                    borderRadius: BorderRadius.circular(kDefaultPadding / 4),
                  ),
                  child: Text(
                    currency,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (canAdd)
            GestureDetector(
              onTap: onToggleForm,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2 + 2,
                  vertical: kDefaultPadding / 4,
                ),
                decoration: BoxDecoration(
                  color: formExpanded
                      ? theme.primaryColor.withValues(alpha: 0.1)
                      : theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(kDefaultPadding),
                  border: Border.all(
                    color: formExpanded
                        ? theme.primaryColor.withValues(alpha: 0.4)
                        : theme.dividerColor,
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      formExpanded ? LucideIcons.x : LucideIcons.plus,
                      size: 14,
                      color: formExpanded
                          ? theme.primaryColor
                          : theme.primaryColorDark,
                    ),
                    const SizedBox(width: kDefaultPadding / 4),
                    Text(
                      formExpanded ? context.t.cancel : context.t.plans_add,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: formExpanded
                            ? theme.primaryColor
                            : theme.primaryColorDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddForm extends StatelessWidget {
  const _AddForm({
    required this.nameCtrl,
    required this.amountCtrl,
    required this.discountCtrl,
    required this.interval,
    required this.onIntervalChanged,
    required this.onAdd,
  });

  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;
  final TextEditingController discountCtrl;
  final String interval;
  final ValueChanged<String?> onIntervalChanged;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _InputField(
                  label: context.t.plans_name,
                  controller: nameCtrl,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Expanded(
                child: _InputField(
                  label: context.t.plans_amount,
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Expanded(
                child: _InputField(
                  label: context.t.plans_discount,
                  controller: discountCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 2),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: interval,
                  isDense: true,
                  decoration: InputDecoration(
                    labelText: context.t.plans_interval,
                    labelStyle: theme.textTheme.labelSmall,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 2 + 2,
                      vertical: kDefaultPadding / 2,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                      borderSide: BorderSide(color: theme.dividerColor),
                    ),
                  ),
                  items: _kIntervals
                      .map(
                        (v) => DropdownMenuItem(
                          value: v,
                          child: Text(
                            _intervalLabel(context, v).capitalizeFirst(),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: onIntervalChanged,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              TextButton(onPressed: onAdd, child: Text(context.t.plans_add)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.controller,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: theme.textTheme.bodySmall,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: theme.textTheme.labelSmall,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2 + 2,
          vertical: kDefaultPadding / 2,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        ),
      ),
    );
  }
}

class PlansPriceCard extends StatelessWidget {
  const PlansPriceCard({
    super.key,
    required this.price,
    required this.currencyLabel,
    required this.onDelete,
    this.fillHeight = false,
  });

  final YakiProPrice price;
  final String currencyLabel;
  final VoidCallback? onDelete;

  /// Pushes the price row to the bottom of the card. Only safe when the
  /// card's height is bounded (e.g. inside a fixed-height horizontal list).
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNew = price.id == null;

    return Container(
      width: 200,
      padding: const EdgeInsets.all(kDefaultPadding / 2 + 2),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(
          color: isNew
              ? theme.primaryColor.withValues(alpha: 0.4)
              : theme.dividerColor,
          width: isNew ? 1.5 : 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2 - 2,
                    vertical: kDefaultPadding / 4 - 2,
                  ),
                  decoration: BoxDecoration(
                    color: isNew
                        ? theme.primaryColor.withValues(alpha: 0.08)
                        : theme.cardColor,
                    border: Border.all(
                      color: isNew
                          ? theme.primaryColor.withValues(alpha: 0.3)
                          : theme.dividerColor,
                      width: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(kDefaultPadding / 4),
                  ),
                  child: Text(
                    price.name,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isNew ? theme.primaryColor : null,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (onDelete != null)
                Padding(
                  padding: const EdgeInsets.only(left: kDefaultPadding / 4),
                  child: GestureDetector(
                    onTap: onDelete,
                    child: const AppIcon(
                      LucideIcons.trash2,
                      size: 16,
                      color: Colors.red,
                    ),
                  ),
                ),
            ],
          ),
          if (fillHeight)
            const Spacer()
          else
            const SizedBox(height: kDefaultPadding / 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                currencyLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Flexible(
                child: Text(
                  price.amount.truncateToDouble() == price.amount
                      ? price.amount.toInt().toString()
                      : price.amount.toStringAsFixed(2),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                context.t.plans_per_interval(
                  interval: _intervalLabel(context, price.interval),
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ],
          ),
          if (price.discount > 0)
            Text(
              context.t.plans_discount_off(
                percent: price.discount.toStringAsFixed(0),
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}
