import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:yaki_pro/views/widgets/modal_sheet_container.dart';

import '../../../logic/metadata_cubit/metadata_cubit.dart';
import '../../../logic/subscribers_cubit/subscribers_cubit.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/utils.dart';
import '../../pricing/premium_gate.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/profile_picture.dart';
import '../../widgets/response_snackbar.dart';
import 'subscriber_tile.dart';

class DirectTab extends StatelessWidget {
  const DirectTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<SubscribersCubit, SubscribersState>(
      builder: (context, state) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                kDefaultPadding / 2 + 2,
                kDefaultPadding,
                kDefaultPadding / 4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.t.subs_direct_title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.highlightColor,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showAddSheet(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kDefaultPadding / 2 + 2,
                        vertical: kDefaultPadding / 4,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const AppIcon(LucideIcons.userPlus, size: 16),
                    label: Text(context.t.subs_add_btn),
                  ),
                ],
              ),
            ),
            state.directSubscribers.isEmpty
                ? SubscribersEmptyState(message: context.t.subs_direct_empty)
                : ListView.separated(
                    shrinkWrap: true,
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      kDefaultPadding / 4,
                      kDefaultPadding,
                      kDefaultPadding,
                    ),
                    itemCount: state.directSubscribers.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: kDefaultPadding / 2),
                    itemBuilder: (context, i) {
                      final sub = state.directSubscribers[i];
                      return SubscriberTile(
                        pubkey: sub.pubkey,
                        showRemove: true,
                        onRemove: () => _confirmRemove(context, sub.id),
                      );
                    },
                  ),
          ],
        );
      },
    );
  }

  Future<void> _confirmRemove(BuildContext context, String eventId) async {
    final cubit = context.read<SubscribersCubit>();
    final removeFailed = context.t.subs_remove_failed;

    await showCupertinoCustomDialogue(
      context: context,
      title: context.t.subs_remove_title,
      description: context.t.subs_remove_desc,
      buttonText: context.t.subs_remove_confirm,
      buttonTextColor: kRed,
      onClicked: () {
        Navigator.of(context).pop();
        cubit.removeDirectSubscriber(eventId).then((ok) {
          if (!ok) BotToastUtils.showError(removeFailed);
        });
      },
    );
  }

  void _showAddSheet(BuildContext context) {
    if (!requireSubscription(context)) return;

    final cubit = context.read<SubscribersCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const _AddSubscriberSheet()),
    );
  }
}

class _AddSubscriberSheet extends StatefulWidget {
  const _AddSubscriberSheet();

  @override
  State<_AddSubscriberSheet> createState() => _AddSubscriberSheetState();
}

class _AddSubscriberSheetState extends State<_AddSubscriberSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  late final SubscribersCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<SubscribersCubit>();
  }

  @override
  void dispose() {
    _cubit.clearSearch();
    _ctrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String val) {
    _debounce?.cancel();
    final trimmed = val.trim();
    final cubit = _cubit;
    if (trimmed.isEmpty) {
      cubit.clearSearch();
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => cubit.searchUsers(trimmed),
    );
  }

  Future<void> _add(String pubkey) async {
    final cubit = context.read<SubscribersCubit>();
    final addFailed = context.t.subs_add_failed;
    Navigator.pop(context);
    final ok = await cubit.addDirectSubscriber(pubkey);
    if (!ok) BotToastUtils.showError(addFailed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ModalSheetContainer(
      padding: EdgeInsets.fromLTRB(0, 0, 0, bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(
                top: kDefaultPadding / 2 + 2,
                bottom: kDefaultPadding / 2 - 2,
              ),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding / 4,
              kDefaultPadding / 2 - 2,
              0,
            ),
            child: Text(
              context.t.subs_add_title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding / 2 + 2,
              kDefaultPadding,
              kDefaultPadding / 2 - 2,
            ),
            child: TextField(
              controller: _ctrl,
              onChanged: _onChanged,
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.t.subs_add_hint,
                prefixIcon: const AppIcon(LucideIcons.search, size: 20),
                filled: true,
                fillColor: theme.cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
                  borderSide: BorderSide(color: theme.dividerColor, width: 0.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
                  borderSide: BorderSide(color: theme.primaryColor, width: 1),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2 + 4,
                  vertical: kDefaultPadding / 2 + 2,
                ),
              ),
            ),
          ),
          BlocBuilder<SubscribersCubit, SubscribersState>(
            buildWhen: (p, c) =>
                p.searchStatus != c.searchStatus ||
                p.searchResults != c.searchResults,
            builder: (context, state) {
              if (state.searchStatus == SearchStatus.searching) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: kDefaultPadding * 1.5,
                  ),
                  child: Center(
                    child: SpinKitCircle(color: theme.primaryColor, size: 28),
                  ),
                );
              }
              if (state.searchStatus == SearchStatus.done &&
                  state.searchResults.isNotEmpty) {
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      kDefaultPadding / 4,
                      kDefaultPadding,
                      kDefaultPadding,
                    ),
                    itemCount: state.searchResults.length,
                    itemBuilder: (context, i) {
                      final m = state.searchResults[i];
                      return _SearchResultTile(
                        metadata: m,
                        onAdd: () => _add(m.pubkey),
                      );
                    },
                  ),
                );
              }
              if (state.searchStatus == SearchStatus.done) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding,
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        AppIcon(
                          LucideIcons.userSearch,
                          size: 40,
                          color: theme.highlightColor.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: kDefaultPadding / 2 - 2),
                        Text(
                          context.t.subs_no_results,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.highlightColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding,
                ),
                child: Center(
                  child: Text(
                    context.t.subs_add_hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor.withValues(alpha: 0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatefulWidget {
  const _SearchResultTile({required this.metadata, required this.onAdd});
  final Metadata metadata;
  final VoidCallback onAdd;

  @override
  State<_SearchResultTile> createState() => _SearchResultTileState();
}

class _SearchResultTileState extends State<_SearchResultTile> {
  @override
  void initState() {
    super.initState();
    if (widget.metadata.name.isEmpty && widget.metadata.displayName.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        metadataCubit.requestMetadata(widget.metadata.pubkey);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = widget.metadata.pubkey;

    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (prev, curr) =>
          prev.metadataCache[pubkey] != curr.metadataCache[pubkey],
      builder: (context, metaState) {
        final cached = metaState.metadataCache[pubkey];
        final name = widget.metadata.displayName.isNotEmpty
            ? widget.metadata.displayName
            : widget.metadata.name.isNotEmpty
            ? widget.metadata.name
            : cached?.displayName.isNotEmpty == true
            ? cached!.displayName
            : cached?.name ?? '';
        final picture = widget.metadata.picture.isNotEmpty
            ? widget.metadata.picture
            : cached?.picture ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: kDefaultPadding / 2 - 2),
          padding: const EdgeInsets.symmetric(
            horizontal: kDefaultPadding / 2 + 2,
            vertical: kDefaultPadding / 2,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
          ),
          child: Row(
            children: [
              ProfilePicture2(
                size: 40,
                pubkey: pubkey,
                image: picture,
                padding: 0,
                strokeWidth: 1,
                strokeColor: theme.dividerColor,
                onClicked: () {},
              ),
              const SizedBox(width: kDefaultPadding / 2 + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name.isNotEmpty)
                      Text(
                        name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      '${pubkey.substring(0, 8)}…'
                      '${pubkey.substring(pubkey.length - 8)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.highlightColor,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2 - 2),
              _AddButton(onTap: widget.onAdd, label: context.t.subs_add_btn),
            ],
          ),
        );
      },
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius: BorderRadius.circular(kDefaultPadding),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
