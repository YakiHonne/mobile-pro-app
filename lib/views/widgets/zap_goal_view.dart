import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../common/nostr_features/zap_goals.dart';
import '../../models/article_model.dart';
import '../../utils/utils.dart';
import 'app_icon.dart';
import 'data_providers.dart';
import 'dotted_container.dart';
import 'modal_sheet_container.dart';
import 'profile_picture.dart';
import 'zap_goal_fields.dart';

class ZapGoalView extends HookWidget {
  const ZapGoalView({super.key, required this.owner, required this.article});

  final Metadata owner;
  final Article article;

  @override
  Widget build(BuildContext context) {
    final future = useMemoized(() => ZapGoals.forArticle(article), [
      article.id,
      article.isDraft,
    ]);
    final snapshot = useFuture(future, preserveState: false);
    final goal = snapshot.data;
    if (snapshot.connectionState == ConnectionState.waiting &&
        !article.isDraft &&
        article.goalTags.isNotEmpty) {
      return _zapGoalLoading(context);
    }
    if (goal == null) {
      return const SizedBox.shrink();
    }
    return _LiveZapGoalCard(
      key: ValueKey(goal.event.id),
      goal: goal,
      owner: owner,
      address: article.address,
    );
  }
}

class _LiveZapGoalCard extends HookWidget {
  const _LiveZapGoalCard({
    super.key,
    required this.goal,
    required this.owner,
    required this.address,
  });

  final ZapGoal goal;
  final Metadata owner;
  final String address;

  @override
  Widget build(BuildContext context) {
    final changed = useState(false);
    final stream = useMemoized(
      () => ZapGoals.progress(goal, owner, articleAddress: address),
      [goal.event.id, owner.pubkey, owner.lud16, owner.lud06, address],
    );
    final progress = useStream(stream, preserveState: false);
    final totals = progress.data;
    final date = goal.closedAt;
    final expiresAt = date == null || date.abs() > 8640000000000
        ? null
        : DateTime.fromMillisecondsSinceEpoch(date * 1000);
    useEffect(() {
      final delay = expiresAt?.difference(DateTime.now());
      if (delay == null || delay <= Duration.zero) {
        return null;
      }
      final timer = Timer(delay, () => changed.value = !changed.value);
      return timer.cancel;
    }, [expiresAt]);

    final supporters = totals?.zappers.entries.toList() ?? []
      ..sort((a, b) => b.value.compareTo(a.value));

    return ZapGoalCard(
      goal: goal,
      progress: totals,
      loading: progress.connectionState == ConnectionState.waiting,
      supporters: supporters.isEmpty
          ? null
          : _GoalSupporters(
              entries: supporters,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: kTransparent,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => _GoalSupportersSheet(entries: supporters),
              ),
            ),
    );
  }
}

class ZapGoalCard extends StatelessWidget {
  const ZapGoalCard({
    super.key,
    required this.goal,
    required this.progress,
    this.loading = false,
    this.supporters,
    this.onContribute,
  });

  final ZapGoal goal;
  final ZapGoalProgress? progress;
  final bool loading;
  final Widget? supporters;
  final VoidCallback? onContribute;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return _zapGoalLoading(context);
    }

    final theme = Theme.of(context);
    final strings = context.t;
    final totals = progress;
    final received = BigInt.from(totals?.millisats ?? 0);
    final percent = received * BigInt.from(100) ~/ goal.millisats;
    final ratio = received.toDouble() / goal.millisats.toDouble();
    final reached = received >= goal.millisats;
    final color = reached ? kGreen : theme.primaryColor;
    final amounts = NumberFormat.decimalPattern();
    final date = goal.closedAt;
    final expiresAt = date == null || date.abs() > 8640000000000
        ? null
        : DateTime.fromMillisecondsSinceEpoch(date * 1000);

    final label = reached ? strings.zapGoalReached : strings.zapGoalLabel;
    final pillRadius = BorderRadius.circular(kDefaultPadding * 2);
    final badge = Material(
      color: theme.cardColor,
      shape: StadiumBorder(
        side: BorderSide(color: theme.dividerColor, width: 0.5),
      ),
      child: InkWell(
        borderRadius: pillRadius,
        onTap: onContribute,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 2,
            vertical: kDefaultPadding / 4,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: kDefaultPadding / 4,
            children: [
              AppIcon(
                FeatureIcons.zaps,
                size: kDefaultPadding * 0.7,
                color: color,
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kDefaultPadding / 4,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Row(
            spacing: kDefaultPadding / 2,
            children: [
              Expanded(
                child: Text(
                  goal.event.content.capitalizeFirst(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?supporters,
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.45,
                ),
                child: onContribute == null
                    ? badge
                    : Tooltip(message: strings.contributeZapGoal, child: badge),
              ),
            ],
          ),
        ),
        Row(
          spacing: kDefaultPadding / 2,
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: totals == null
                    ? Text(
                        strings.zapGoalUnverified,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.hintColor,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$percent%',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            color: reached ? kGreen : theme.primaryColorDark,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
              ),
            ),
            if (expiresAt != null)
              Flexible(
                child: Text(
                  strings.zapGoalEnds(
                    date: MaterialLocalizations.of(
                      context,
                    ).formatShortDate(expiresAt),
                  ),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.hintColor,
                  ),
                ),
              ),
          ],
        ),
        if (totals != null)
          _GoalProgressBar(
            ratio: ratio.clamp(0.0, 1.0),
            color: color,
            label: strings.zapGoalTally(
              received: amounts.format(totals.millisats ~/ 1000),
              target: formatZapGoalSats(goal, amounts),
            ),
          ),
      ],
    );

    return _zapGoalSurface(context, child: content);
  }
}

Widget _zapGoalLoading(BuildContext context) {
  return _zapGoalSurface(
    context,
    child: SizedBox(
      width: double.infinity,
      height: kDefaultPadding * 4,
      child: Center(
        child: SpinKitCircle(
          color: Theme.of(context).primaryColor,
          size: kDefaultPadding,
        ),
      ),
    ),
  );
}

Widget _zapGoalSurface(BuildContext context, {required Widget child}) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 2),
    child: Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(color: theme.dividerColor, width: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.5),
      ),
      child: child,
    ),
  );
}

class _GoalSupporters extends StatelessWidget {
  const _GoalSupporters({required this.entries, required this.onTap});

  final List<MapEntry<String, int>> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const diameter = kDefaultPadding * 1.1;
    const offset = kDefaultPadding * 0.65;
    final visible = entries.take(5).toList();

    return Tooltip(
      message: context.t.zappers.capitalizeFirst(),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: kDefaultPadding / 4,
          children: [
            SizedBox(
              height: diameter,
              width: diameter + (visible.length - 1) * offset,
              child: Stack(
                children: [
                  for (final (index, entry) in visible.indexed)
                    PositionedDirectional(
                      start: index * offset,
                      child: MetadataProvider(
                        pubkey: entry.key,
                        child: (metadata, _) => ProfilePicture2(
                          image: metadata.picture,
                          pubkey: metadata.pubkey,
                          size: diameter,
                          padding: 0,
                          strokeWidth: 1,
                          strokeColor: Theme.of(context).cardColor,
                          onClicked: onTap,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (entries.length > visible.length)
              Text(
                '+${entries.length - visible.length}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _GoalSupportersSheet extends StatelessWidget {
  const _GoalSupportersSheet({required this.entries});

  final List<MapEntry<String, int>> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amounts = NumberFormat.decimalPattern();

    return ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: ModalSheetContainer(
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ModalBottomSheetHandle(),
                Padding(
                  padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
                  child: Text(
                    context.t.zappers.capitalizeFirst(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding,
                      vertical: kDefaultPadding / 2,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return MetadataProvider(
                        pubkey: entry.key,
                        child: (metadata, _) => Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: kDefaultPadding / 4,
                          ),
                          child: Row(
                            spacing: kDefaultPadding / 2,
                            children: [
                              ProfilePicture2(
                                image: metadata.picture,
                                pubkey: metadata.pubkey,
                                size: kDefaultPadding * 2,
                                padding: 0,
                                strokeWidth: 1,
                                strokeColor: theme.dividerColor,
                                onClicked: () {},
                              ),
                              Expanded(
                                child: Text(
                                  metadata.getName().capitalizeFirst(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              Text(
                                '${amounts.format(entry.value ~/ 1000)} ${context.t.sats}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalProgressBar extends StatelessWidget {
  const _GoalProgressBar({
    required this.ratio,
    required this.color,
    required this.label,
  });

  final double ratio;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(kDefaultPadding * 2);
    return Semantics(
      label: label,
      child: SizedBox(
        width: double.infinity,
        height:
            MediaQuery.textScalerOf(context).scale(
              theme.textTheme.labelMedium?.fontSize ?? kDefaultPadding / 2,
            ) +
            kDefaultPadding * 0.75,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            color: Color.alphaBlend(
              theme.dividerColor.withValues(alpha: 0.45),
              theme.scaffoldBackgroundColor,
            ),
          ),
          child: Stack(
            alignment: AlignmentDirectional.centerEnd,
            children: [
              if (ratio > 0)
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: ratio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.centerStart,
                          end: AlignmentDirectional.centerEnd,
                          colors: [Color.lerp(color, kWhite, 0.35)!, color],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.30),
                            blurRadius: kDefaultPadding / 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2,
                ),
                child: ExcludeSemantics(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: ratio >= 0.95 ? kBlack : theme.primaryColorDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
