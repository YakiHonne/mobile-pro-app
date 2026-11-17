enum IdentityStorageFailureReason {
  unavailable,
  legacyMigrationBlocked,
  interruptedUpdate,
  profileInUse,
  signerUnavailable,
}

class IdentityStorageFailure implements Exception {
  const IdentityStorageFailure(this.reason);

  final IdentityStorageFailureReason reason;
}

/// Guidance for an identity update whose persistent outcome may be uncertain.
String identityMutationGuidance(String languageCode) => switch (languageCode) {
  'es' =>
    'No se pudo confirmar el cambio de cuenta. Cierra Yaki Pro y vuelve a abrirlo. Si el problema continúa, contacta con soporte; no elimines el perfil.',
  'fr' =>
    'La modification du compte n’a pas pu être confirmée. Quittez Yaki Pro et rouvrez-le. Si le problème persiste, contactez l’assistance sans supprimer le profil.',
  'ja' =>
    'アカウントの変更を確認できませんでした。Yaki Proを終了して再度開いてください。問題が続く場合は、プロファイルを削除せずサポートにお問い合わせください。',
  'zh' => '无法确认账户更改。请退出并重新打开 Yaki Pro。如果问题仍然存在，请联系支持，且不要删除配置文件。',
  _ =>
    'The account change could not be confirmed. Quit and reopen Yaki Pro. If the problem continues, contact support; do not delete the profile.',
};
