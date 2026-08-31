// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:yaki_pro/utils/theme/custom/buttons_theme.dart';

import '../../common/media_handler/media_handler.dart';
import '../../logic/write_article_cubit/write_article_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../pricing/premium_gate.dart';
import 'widgets/article_publish_sections.dart';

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
    try {
      if (!await canMarkPremium(context)) cubit.togglePremium();
    } finally {
      if (mounted) setState(() => _checkingPremium = false);
    }
  }

  final _summaryController = TextEditingController();
  final _tagController = TextEditingController();
  bool _publishing = false;

  @override
  void initState() {
    super.initState();
    _summaryController.text = context.read<WriteArticleCubit>().state.excerpt;
  }

  @override
  void dispose() {
    _summaryController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final file = await MediaHandler.selectMedia(MediaType.image);
    if (file == null) return;
    final cancel = BotToastUtils.showLoading();
    final data = await mediaServersCubit.uploadMedia(file: file);
    cancel.call();
    if (data['url'] != null) {
      context.read<WriteArticleCubit>().setImage(data['url']!);
      context.read<WriteArticleCubit>().addImeta(data);
    }
  }

  Future<void> _publish(bool isDraft) async {
    final signer = currentSigner;
    if (signer == null) return;
    setState(() => _publishing = true);

    await context.read<WriteArticleCubit>().publish(
      isDraft: isDraft,
      signer: signer,
      onSuccess: (_) {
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
                          onChanged:
                              context.read<WriteArticleCubit>().setExcerpt,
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
                    ? const Center(
                        child: SpinKitCircle(color: kWhite, size: 32),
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
