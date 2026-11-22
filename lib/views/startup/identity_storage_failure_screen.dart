import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../desktop/desktop_route_dropper.dart';
import '../../logic/settings_cubit/identity_storage_failure.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/desktop_window_inset.dart';
import '../../utils/theme/desktop_theme.dart';
import '../../utils/theme/no_hover_theme.dart';

class IdentityStorageFailureApp extends StatelessWidget {
  const IdentityStorageFailureApp({
    super.key,
    required this.reason,
    this.restorePrevious,
    this.resumePending = false,
    this.keepSaved,
    this.keepOld,
  });

  final IdentityStorageFailureReason reason;
  final Future<void> Function()? restorePrevious;
  final bool resumePending;
  final Future<void> Function()? keepSaved;
  final Future<void> Function()? keepOld;

  @override
  Widget build(BuildContext context) {
    final body = _IdentityStorageFailureBody(
      reason: reason,
      restorePrevious: restorePrevious,
      resumePending: resumePending,
      keepSaved: keepSaved,
      keepOld: keepOld,
    );
    return MaterialApp(
      theme: withoutHoverHighlights(
        isDesktopPlatform ? desktopTheme(ThemeData()) : ThemeData(),
      ),
      builder: (context, child) => DesktopWindowInset(child: child!),
      onGenerateInitialRoutes: initialRoutesForPlatform(
        isDesktop: isDesktopPlatform,
        rootBuilder: (_) => body,
      ),
      routes: isDesktopPlatform ? {'/': (_) => body} : {},
      supportedLocales: const [
        Locale('en'),
        Locale('es'),
        Locale('fr'),
        Locale('ja'),
        Locale('zh'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: isDesktopPlatform ? null : body,
    );
  }
}

class _IdentityStorageFailureBody extends StatefulWidget {
  const _IdentityStorageFailureBody({
    required this.reason,
    this.restorePrevious,
    required this.resumePending,
    this.keepSaved,
    this.keepOld,
  });
  final IdentityStorageFailureReason reason;
  final Future<void> Function()? restorePrevious;
  final bool resumePending;
  final Future<void> Function()? keepSaved;
  final Future<void> Function()? keepOld;

  @override
  State<_IdentityStorageFailureBody> createState() =>
      _IdentityStorageFailureBodyState();
}

class _IdentityStorageFailureBodyState
    extends State<_IdentityStorageFailureBody> {
  bool _working = false;
  bool _restored = false;
  bool _failed = false;

  Future<void> _runRecovery(Future<void> Function() action) async {
    setState(() {
      _working = true;
      _failed = false;
    });
    try {
      await action();
      if (mounted) {
        setState(() {
          _restored = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final language = Localizations.localeOf(context).languageCode;
        final strings = _messages[language] ?? _messages['en']!;
        final recovery =
            _recoveryMessages[language] ?? _recoveryMessages['en']!;
        final pending =
            _pendingRecoveryMessages[language] ??
            _pendingRecoveryMessages['en']!;
        final conflict =
            _conflictMessages[language] ?? _conflictMessages['en']!;
        return Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings[0],
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      strings[switch (widget.reason) {
                        IdentityStorageFailureReason.unavailable => 1,
                        IdentityStorageFailureReason.legacyMigrationBlocked =>
                          2,
                        IdentityStorageFailureReason.interruptedUpdate => 3,
                        IdentityStorageFailureReason.profileInUse => 4,
                        IdentityStorageFailureReason.signerUnavailable => 5,
                      }],
                    ),
                    if (widget.keepSaved != null && widget.keepOld != null) ...[
                      const SizedBox(height: 16),
                      Text(conflict[0]),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _working || _restored
                            ? null
                            : () => _runRecovery(widget.keepSaved!),
                        child: Text(conflict[1]),
                      ),
                      OutlinedButton(
                        onPressed: _working || _restored
                            ? null
                            : () => _runRecovery(widget.keepOld!),
                        child: Text(conflict[2]),
                      ),
                      if (_restored) Text(conflict[3]),
                      if (_failed) Text(recovery[3]),
                    ],
                    if (widget.restorePrevious != null) ...[
                      const SizedBox(height: 16),
                      Text(widget.resumePending ? pending[0] : recovery[0]),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _working || _restored
                            ? null
                            : () async {
                                setState(() {
                                  _working = true;
                                  _failed = false;
                                });
                                try {
                                  await widget.restorePrevious!();
                                  if (mounted) {
                                    setState(() {
                                      _restored = true;
                                    });
                                  }
                                } catch (_) {
                                  if (mounted) {
                                    setState(() {
                                      _failed = true;
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() {
                                      _working = false;
                                    });
                                  }
                                }
                              },
                        child: Text(
                          widget.resumePending ? pending[1] : recovery[1],
                        ),
                      ),
                      if (_restored)
                        Text(widget.resumePending ? pending[2] : recovery[2]),
                      if (_failed) Text(recovery[3]),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

const _conflictMessages = <String, List<String>>{
  'en': [
    'Two different saved identities were found. Choose which to keep. The other records will be preserved in this profile.',
    'Keep saved identity',
    'Keep older identity',
    'Identity selected. Quit and reopen Yaki Pro to validate it.',
  ],
  'es': [
    'Se encontraron dos identidades distintas. Elige cuál conservar. Los demás registros se conservarán en este perfil.',
    'Conservar identidad guardada',
    'Conservar identidad anterior',
    'Identidad seleccionada. Cierra y abre Yaki Pro para validarla.',
  ],
  'fr': [
    'Deux identités différentes ont été trouvées. Choisissez celle à conserver. Les autres données seront conservées dans ce profil.',
    'Garder l’identité enregistrée',
    'Garder l’ancienne identité',
    'Identité sélectionnée. Quittez et rouvrez Yaki Pro pour la valider.',
  ],
  'ja': [
    '異なる本人情報が2つ見つかりました。保持する情報を選択してください。もう一方の記録もこのプロファイルに保持されます。',
    '保存済みの本人情報を保持',
    '以前の本人情報を保持',
    '本人情報を選択しました。Yaki Proを再起動して確認してください。',
  ],
  'zh': [
    '发现两个不同的身份。请选择要保留的身份，其他记录将保存在此配置文件中。',
    '保留已保存的身份',
    '保留旧身份',
    '已选择身份。请退出并重新打开 Yaki Pro 进行验证。',
  ],
};

const _pendingRecoveryMessages = <String, List<String>>{
  'en': [
    'A first account update was interrupted before it was saved. You can finish the saved update; its original record will be preserved.',
    'Finish account update',
    'Account update restored. Quit and reopen Yaki Pro to validate the identity.',
  ],
  'es': [
    'La primera actualización de cuenta se interrumpió antes de guardarse. Puedes completarla; se conservará el registro original.',
    'Completar actualización',
    'Actualización restaurada. Cierra y abre Yaki Pro para validar la identidad.',
  ],
  'fr': [
    'La première mise à jour du compte a été interrompue avant son enregistrement. Vous pouvez la terminer ; l’enregistrement original sera conservé.',
    'Terminer la mise à jour',
    'Mise à jour restaurée. Quittez et rouvrez Yaki Pro pour valider l’identité.',
  ],
  'ja': [
    '最初のアカウント更新は保存前に中断されました。更新を完了できます。元の記録は保持されます。',
    'アカウント更新を完了',
    '更新を復元しました。Yaki Proを再起動して本人情報を確認してください。',
  ],
  'zh': [
    '首次账户更新在保存前中断。您可以完成该更新；原始记录将被保留。',
    '完成账户更新',
    '账户更新已恢复。请退出并重新打开 Yaki Pro 验证身份。',
  ],
};

const _recoveryMessages = <String, List<String>>{
  'en': [
    'A previous saved identity is available in this profile. Restoring it may omit later changes; the current data will be preserved.',
    'Restore previous identity',
    'Previous identity restored. Quit and reopen Yaki Pro to validate it.',
    'Recovery could not be completed. Keep the profile and contact support.',
  ],
  'es': [
    'Hay una identidad anterior en este perfil. Al restaurarla pueden faltar cambios posteriores; se conservarán los datos actuales.',
    'Restaurar identidad anterior',
    'Identidad anterior restaurada. Cierra y abre Yaki Pro para validarla.',
    'No se pudo completar la recuperación. Conserva el perfil y contacta con soporte.',
  ],
  'fr': [
    'Une identité précédente est disponible dans ce profil. Sa restauration peut omettre des changements ultérieurs ; les données actuelles seront conservées.',
    'Restaurer l’identité précédente',
    'Identité précédente restaurée. Quittez et rouvrez Yaki Pro pour la valider.',
    'La récupération a échoué. Conservez le profil et contactez l’assistance.',
  ],
  'ja': [
    'このプロファイルには以前の本人情報があります。復元すると後の変更が含まれない場合があります。現在のデータは保持されます。',
    '以前の本人情報を復元',
    '以前の本人情報を復元しました。Yaki Proを再起動して確認してください。',
    '復旧できませんでした。プロファイルを保持してサポートにお問い合わせください。',
  ],
  'zh': [
    '此配置文件中有先前保存的身份。恢复可能不包含之后的更改；当前数据将被保留。',
    '恢复先前身份',
    '已恢复先前身份。请退出并重新打开 Yaki Pro 进行验证。',
    '无法完成恢复。请保留配置文件并联系支持。',
  ],
};

const _messages = <String, List<String>>{
  'en': [
    'Account storage could not be opened',
    'Unlock your system credential store, then quit and reopen Yaki Pro. If the problem continues, contact support. Your account data has not been cleared.',
    'This profile contains older account data that cannot yet be safely restored on desktop. Do not delete the profile. Contact support for recovery guidance.',
    'An account update was interrupted or the stored identity does not match. Do not delete the profile or retry sign-in. Contact support for recovery guidance.',
    'The account profile is already in use or cannot be locked. Close other instances of Yaki Pro, then quit and reopen this app. If the problem continues, contact support.',
    'The selected account signer is unavailable. Check the signer connection, then quit and reopen Yaki Pro. If it remains unavailable, contact support. Do not delete the profile.',
  ],
  'es': [
    'No se pudo abrir el almacenamiento de la cuenta',
    'Desbloquea el almacén de credenciales del sistema, cierra Yaki Pro y vuelve a abrirlo. Si el problema continúa, contacta con soporte. Los datos de tu cuenta no se han borrado.',
    'Este perfil contiene datos antiguos que aún no se pueden restaurar de forma segura en escritorio. No elimines el perfil. Contacta con soporte para recibir ayuda.',
    'Una actualización de la cuenta se interrumpió o la identidad guardada no coincide. No elimines el perfil ni vuelvas a iniciar sesión. Contacta con soporte para recibir ayuda.',
    'El perfil ya está en uso o no se puede bloquear. Cierra otras instancias de Yaki Pro y vuelve a abrir la aplicación. Si el problema continúa, contacta con soporte.',
    'El firmante de la cuenta seleccionada no está disponible. Comprueba la conexión, cierra Yaki Pro y vuelve a abrirlo. Si sigue sin estar disponible, contacta con soporte. No elimines el perfil.',
  ],
  'fr': [
    'Impossible d’ouvrir le stockage du compte',
    'Déverrouillez le stockage des identifiants du système, puis quittez et rouvrez Yaki Pro. Si le problème persiste, contactez l’assistance. Les données de votre compte n’ont pas été effacées.',
    'Ce profil contient d’anciennes données qui ne peuvent pas encore être restaurées en toute sécurité sur ordinateur. Ne supprimez pas le profil. Contactez l’assistance pour obtenir de l’aide.',
    'Une mise à jour du compte a été interrompue ou l’identité enregistrée ne correspond pas. Ne supprimez pas le profil et ne réessayez pas de vous connecter. Contactez l’assistance.',
    'Le profil est déjà utilisé ou ne peut pas être verrouillé. Fermez les autres instances de Yaki Pro, puis rouvrez l’application. Si le problème persiste, contactez l’assistance.',
    'Le signataire du compte sélectionné est indisponible. Vérifiez sa connexion, puis quittez et rouvrez Yaki Pro. Si le problème persiste, contactez l’assistance. Ne supprimez pas le profil.',
  ],
  'ja': [
    'アカウントの保存データを開けません',
    'システムの認証情報ストアのロックを解除し、Yaki Proを終了してから再度開いてください。問題が続く場合はサポートにお問い合わせください。アカウントデータは削除されていません。',
    'このプロファイルには、デスクトップでまだ安全に復元できない古いアカウントデータがあります。プロファイルを削除せず、サポートに復旧方法をお問い合わせください。',
    'アカウントの更新が中断されたか、保存された本人情報が一致しません。プロファイルを削除したり再度ログインしたりせず、サポートにお問い合わせください。',
    'アカウントのプロファイルが使用中か、ロックできません。他のYaki Proを終了し、このアプリを再起動してください。問題が続く場合はサポートにお問い合わせください。',
    '選択したアカウントの署名者を利用できません。接続を確認してYaki Proを再起動してください。解決しない場合はプロファイルを削除せず、サポートにお問い合わせください。',
  ],
  'zh': [
    '无法打开账户存储',
    '请解锁系统凭据存储，然后退出并重新打开 Yaki Pro。如果问题仍然存在，请联系支持。您的账户数据未被清除。',
    '此配置文件包含旧账户数据，目前尚无法在桌面端安全恢复。请勿删除配置文件，并联系支持获取恢复指导。',
    '账户更新已中断或存储的身份信息不匹配。请勿删除配置文件或重试登录，请联系支持获取恢复指导。',
    '账户配置文件正在使用中或无法锁定。请关闭其他 Yaki Pro 实例，然后退出并重新打开此应用。如果问题仍然存在，请联系支持。',
    '所选账户的签名器不可用。请检查签名器连接，然后退出并重新打开 Yaki Pro。如果仍不可用，请联系支持。请勿删除配置文件。',
  ],
};
