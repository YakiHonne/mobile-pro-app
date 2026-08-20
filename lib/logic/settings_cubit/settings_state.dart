// ignore_for_file: public_member_api_docs, sort_constructors_first
part of 'settings_cubit.dart';

class SettingsState extends Equatable {
  final String? key;
  final bool isExternalKey;
  final ExternalKeyType? externalKeyType;
  final Map<String, AppClientModel> appClients;
  final bool refreshSettingData;
  final SettingData? settingsData;

  const SettingsState({
    required this.key,
    required this.isExternalKey,
    required this.externalKeyType,
    required this.appClients,
    required this.refreshSettingData,
    this.settingsData,
  });

  @override
  List<Object?> get props => [
    key,
    isExternalKey,
    externalKeyType,
    refreshSettingData,
    appClients,
  ];

  SettingsState copyWith({
    String? key,
    bool? isExternalKey,
    ExternalKeyType? externalKeyType,
    Map<String, AppClientModel>? appClients,
    bool? refreshSettingData,
    SettingData? settingsData,
  }) {
    return SettingsState(
      key: key ?? this.key,
      isExternalKey: isExternalKey ?? this.isExternalKey,
      externalKeyType: externalKeyType ?? this.externalKeyType,
      appClients: appClients ?? this.appClients,
      refreshSettingData: refreshSettingData ?? this.refreshSettingData,
      settingsData: settingsData ?? this.settingsData,
    );
  }
}
