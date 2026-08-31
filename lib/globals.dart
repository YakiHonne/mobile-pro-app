import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:yaki_pro/logic/media_servers_cubit/media_servers_cubit.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/logic/video_controller_manager_cubit/video_controller_manager_cubit.dart';

import 'common/tracker/umami_tracker.dart';
import 'logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'logic/contact_list_cubit/contact_list_cubit.dart';
import 'logic/metadata_cubit/metadata_cubit.dart';
import 'logic/relay_info_cubit/relay_info_cubit.dart';
import 'logic/relays_progress_cubit/relays_progress_cubit.dart';
import 'logic/routing_cubit/routing_cubit.dart';
import 'logic/settings_cubit/settings_cubit.dart';
import 'logic/single_event_cubit/single_event_cubit.dart';
import 'logic/subscription_cubit/subscription_cubit.dart';
import 'logic/theme_cubit/theme_cubit.dart';
import 'logic/analytics_cubit/analytics_cubit.dart';
import 'logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'repositories/connectivity_repository.dart';
import 'repositories/localdatabase_repository.dart';
import 'repositories/nostr_data_repository.dart';

late SettingsCubit settingsCubit;

late LocalDatabaseRepository localDatabaseRepository;

late ConnectivityService connectivityService;

late NostrDataRepository nostrRepository;

late MediaServersCubit mediaServersCubit;

late VideoControllerManagerCubit videoControllerManagerCubit;

late RoutingCubit routingCubit;

// Nullable: a relay OK can arrive before initializers wire the cubits up.
RelaysProgressCubit? relaysProgressCubit;

late UnsentEventsCubit unsentEventsCubit;

late RelayInfoCubit relayInfoCubit;

late MetadataCubit metadataCubit;

late ThemeCubit themeCubit;

late SingleEventCubit singleEventCubit;

late NostrCore nc;

late ContactListCubit contactListCubit;

late TransitionBuilder botToastBuilder;

late UserRelayList currentUserRelayList;

late bool isExternalSignerInstalled;

late UmamiAnalytics umamiAnalytics;

late BotUtilsLoadingProgressCubit botUtilsLoadingProgressCubit;

late EventSigner actionsSigner;

late BuildContext gc;

RelaySet? feedRelaySet;

EventSigner? currentSigner;

late YakiProAuthCubit yakiProAuthCubit;

late AnalyticsCubit analyticsCubit;

late SubscriptionCubit subscriptionCubit;

final routeObserver = RouteObserver<PageRoute>();
