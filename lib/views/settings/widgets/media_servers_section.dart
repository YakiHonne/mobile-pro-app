import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/media_servers_cubit/media_servers_cubit.dart';
import '../../../utils/utils.dart';
import 'settings_primitives.dart';

/// Blossom server management: add / remove servers, pick the main upload
/// target, toggle mirroring. The media browser itself is a home tab.
class MediaServersSection extends HookWidget {
  const MediaServersSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final addField = useState(false);
    final controller = useTextEditingController();

    return BlocBuilder<MediaServersCubit, MediaServersState>(
      bloc: mediaServersCubit,
      builder: (context, state) {
        final servers = state.blossomServers;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsSectionLabel(context.t.media_servers_section),
            SettingsGroupCard(
              children: [
                if (servers.isNotEmpty)
                  SettingsRow(
                    label: context.t.media_servers_main,
                    sublabel: state.activeBlossomServer,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    kDefaultPadding / 2,
                    kDefaultPadding,
                    kDefaultPadding / 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.t.media_servers_my_list,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          SettingsIconBtn(
                            icon: addField.value
                                ? LucideIcons.x
                                : LucideIcons.plus,
                            onTap: () => addField.value = !addField.value,
                          ),
                        ],
                      ),
                      if (addField.value) ...[
                        const SizedBox(height: kDefaultPadding / 2),
                        TextField(
                          controller: controller,
                          autofocus: true,
                          style: theme.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: context.t.media_servers_add_hint,
                            suffixIcon: IconButton(
                              icon: const Icon(LucideIcons.check, size: 18),
                              onPressed: () async {
                                final ok = await mediaServersCubit
                                    .addBlossomServer(controller.text.trim());
                                if (ok) {
                                  controller.clear();
                                  addField.value = false;
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                      if (servers.isEmpty && !addField.value)
                        Padding(
                          padding:
                              const EdgeInsets.only(top: kDefaultPadding / 2),
                          child: Text(
                            context.t.media_servers_none,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.highlightColor,
                            ),
                          ),
                        ),
                      for (var i = 0; i < servers.length; i++)
                        Padding(
                          padding:
                              const EdgeInsets.only(top: kDefaultPadding / 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  servers[i],
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: state.activeBlossomServer ==
                                            servers[i]
                                        ? kGreen
                                        : theme.primaryColorDark,
                                  ),
                                ),
                              ),
                              if (state.activeBlossomServer != servers[i])
                                SettingsTextBtn(
                                  label: context.t.media_servers_select,
                                  onTap: () =>
                                      mediaServersCubit.selectBlossomServer(i),
                                ),
                              const SizedBox(width: kDefaultPadding / 2),
                              SettingsIconBtn(
                                icon: LucideIcons.trash2,
                                onTap: () =>
                                    mediaServersCubit.deleteBlossomServer(i),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
