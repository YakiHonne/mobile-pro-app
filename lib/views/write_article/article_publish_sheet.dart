// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/utils/theme/custom/buttons_theme.dart';

import '../../common/media_handler/media_handler.dart';
import '../../common/nostr_features/zap_goals.dart';
import '../../logic/write_article_cubit/write_article_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../pricing/premium_gate.dart';
import '../widgets/zap_goal_fields.dart';
import 'widgets/article_publish_sections.dart';
import 'widgets/article_zap_goal_editor.dart';

class ArticlePublishSheet extends StatefulWidget {
  const ArticlePublishSheet({
    super.key,
    required this.onPublished,
    this.scrollController,
  });

  final VoidCallback onPublished;
  final ScrollController? scrollController;

  @override
  State<ArticlePublishSheet> createState() => _ArticlePublishSheetState();
}

class _ArticlePublishSheetState extends State<ArticlePublishSheet> {
  bool _checkingPremium = false;

  Future<void> _togglePremium(bool isPremium) async {
    if (_checkingPremium) return;
    final cubit = context.read<WriteArticleCubit>();
    cubit.togglePremium();
    if (isPremium) return;
    setState(() => _checkingPremium = true);
    var allowed = false;
    try {
      allowed = await canMarkPremium(context);
    } finally {
      // The toggle is optimistic, so revert even if the sheet was dismissed.
      if (!allowed && cubit.canApplyEditorResult && cubit.state.isPremium) {
        cubit.togglePremium();
      }
      if (mounted) setState(() => _checkingPremium = false);
    }
  }

  final _titleController = TextEditingController();
  final _summaryController = TextEditingController();
  final _tagController = TextEditingController();
  bool _publishing = false;
  final _goalAmountController = TextEditingController();
  final _goalDescriptionController = TextEditingController();
  final _goalEndDate = ValueNotifier<DateTime?>(null);
  final _goalAction = ValueNotifier<ArticleGoalAction>(ArticleGoalAction.keep);
  List<String>? _goalTag;

  @override
  void initState() {
    super.initState();
    _titleController.text = context.read<WriteArticleCubit>().state.title;
    final cubit = context.read<WriteArticleCubit>();
    _summaryController.text = cubit.state.excerpt;
    final article = cubit.article;
    final signer = currentSigner;
    if (article != null && signer != null) {
      if (article.pubkey == signer.getPublicKey()) {
        _goalTag = article.goalTags.firstOrNull;
      }
      _refreshGoalTag(cubit, signer);
    }
  }

  Future<void> _refreshGoalTag(
    WriteArticleCubit cubit,
    EventSigner signer,
  ) async {
    final version = await cubit.articleVersionForEdit(signer, isDraft: false);
    if (!mounted) return;
    setState(() => _goalTag = version.tags.firstOrNull);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _summaryController.dispose();
    _tagController.dispose();
    _goalAmountController.dispose();
    _goalDescriptionController.dispose();
    _goalEndDate.dispose();
    _goalAction.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    if (isDesktopPlatform) {
      BotToastUtils.showError(t.desktop_media_files_unavailable);
      return;
    }
    final file = await MediaHandler.selectMedia(MediaType.image);
    if (file == null || !mounted) return;
    final cubit = context.read<WriteArticleCubit>();
    final cancel = BotToastUtils.showLoading();
    late final Map<String, String> data;
    try {
      data = await mediaServersCubit.uploadMedia(file: file);
    } finally {
      cancel();
    }
    if (!mounted || !cubit.canApplyEditorResult) return;
    if (data['url'] != null) {
      cubit.setImage(data['url']!);
      cubit.addImeta(data);
    }
  }

  Future<void> _publish(bool isDraft) async {
    if (_publishing || (_checkingPremium && !isDraft)) return;
    if (context.read<WriteArticleCubit>().state.title.trim().isEmpty ||
        context.read<WriteArticleCubit>().state.content.trim().isEmpty) {
      BotToastUtils.showError(t.article_editor_empty_error);
      return;
    }
    final signer = currentSigner;
    if (signer == null) return;
    ZapGoalDraft? goal;
    if (!isDraft && _goalAction.value == ArticleGoalAction.create) {
      goal = ZapGoalFields.read(
        _goalAmountController,
        _goalDescriptionController,
        _goalEndDate.value,
      );
      if (goal == null) {
        BotToastUtils.showError(context.t.invalidZapGoal);
        return;
      }
    }
    setState(() => _publishing = true);

    await context.read<WriteArticleCubit>().publish(
      isDraft: isDraft,
      signer: signer,
      removeZapGoal: !isDraft && _goalAction.value == ArticleGoalAction.remove,
      zapGoal: !isDraft ? goal : null,
      onSuccess: (_) {
        if (!mounted) return;
        Navigator.of(context).pop();
        widget.onPublished();
      },
    );

    if (mounted) setState(() => _publishing = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<WriteArticleCubit, WriteArticleState>(
      builder: (context, state) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  controller: widget.scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding,
                    vertical: kDefaultPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Handle
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.dividerColor.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: kDefaultPadding),

                      Text(
                        t.publish_modal_title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: kDefaultPadding),

                      if (isDesktopPlatform)
                        PublishSection(
                          label: t.article_editor_title_placeholder,
                          child: TextField(
                            controller: _titleController,
                            onChanged: context
                                .read<WriteArticleCubit>()
                                .setTitle,
                            decoration: publishInputDecoration(
                              context,
                              t.article_editor_title_placeholder,
                            ),
                          ),
                        ),
                      PublishSection(
                        label: t.publish_modal_cover,
                        child: PublishCoverPicker(
                          url: state.imageLink,
                          onPick: _pickCover,
                          onRemove: () =>
                              context.read<WriteArticleCubit>().clearImage(),
                        ),
                      ),
                      PublishSection(
                        label: t.publish_modal_summary,
                        child: TextField(
                          controller: _summaryController,
                          onChanged: context
                              .read<WriteArticleCubit>()
                              .setExcerpt,
                          maxLines: 3,
                          decoration: publishInputDecoration(
                            context,
                            t.publish_modal_summary_placeholder,
                          ),
                        ),
                      ),
                      PublishSection(
                        label: t.publish_modal_tags,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _tagController,
                                    decoration: publishInputDecoration(
                                      context,
                                      t.publish_modal_tags_placeholder,
                                      isDense: true,
                                    ),
                                    onSubmitted: (v) => _addTag(context, v),
                                  ),
                                ),
                                const SizedBox(width: kDefaultPadding / 2),
                                TextButton(
                                  onPressed: () =>
                                      _addTag(context, _tagController.text),
                                  child: Text(t.publish_modal_tag_add),
                                ),
                              ],
                            ),
                            if (state.keywords.isNotEmpty) ...[
                              const SizedBox(height: kDefaultPadding / 2),
                              Wrap(
                                spacing: kDefaultPadding / 4,
                                runSpacing: kDefaultPadding / 4,
                                children: state.keywords
                                    .map(
                                      (kw) => Chip(
                                        label: Text(kw),
                                        onDeleted: () => context
                                            .read<WriteArticleCubit>()
                                            .removeKeyword(kw),
                                        padding: EdgeInsets.zero,
                                        labelPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: kDefaultPadding / 4,
                                            ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (currentSigner != null)
                        ArticleZapGoalEditor(
                          pubkey: currentSigner!.getPublicKey(),
                          goalTag: _goalTag,
                          action: _goalAction,
                          amount: _goalAmountController,
                          description: _goalDescriptionController,
                          endDate: _goalEndDate,
                        ),
                      PublishOptionsCard(
                        children: [
                          PublishToggleRow(
                            title: t.publish_modal_sensitive,
                            subtitle: t.publish_modal_sensitive_desc,
                            value: state.isSensitive,
                            onChanged: context
                                .read<WriteArticleCubit>()
                                .toggleSensitive,
                          ),
                          PublishToggleRow(
                            title: t.note_editor_premium_content,
                            value: state.isPremium,
                            onChanged: () => _togglePremium(state.isPremium),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.only(
                  left: kDefaultPadding,
                  right: kDefaultPadding,
                  top: kDefaultPadding / 2,
                  bottom:
                      MediaQuery.of(context).viewInsets.bottom +
                      kDefaultPadding / 2,
                ),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: theme.dividerColor)),
                ),
                child: _publishing
                    ? Center(
                        child: SpinKitCircle(
                          color: theme.primaryColor,
                          size: 32,
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _publish(true),
                              child: Text(t.publish_modal_save_draft),
                            ),
                          ),
                          const SizedBox(width: kDefaultPadding / 2),
                          Expanded(
                            child: TextButton(
                              onPressed: () => _publish(false),
                              style: TbuttonsTheme.solidTextButtonStyle(
                                theme.primaryColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kDefaultPadding / 2,
                                ),
                              ),
                              child: Text(
                                t.publish_modal_publish,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _addTag(BuildContext context, String value) {
    final kw = value.trim().replaceAll('#', '');
    if (kw.isEmpty) return;
    context.read<WriteArticleCubit>().addKeyword(kw);
    _tagController.clear();
  }
}
