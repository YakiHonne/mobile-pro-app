///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'translations.g.dart';

// Path: <root>
typedef TranslationsEn = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final t = Translations.of(context);
	static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ) {
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	@override final TranslationMetadata<AppLocale, Translations> $meta;

	/// Access flat map
	dynamic operator[](String key) => $meta.getTranslation(key);

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations

	/// en: 'Draft could not be saved. Keep this editor open and retry.'
	String get desktopNoteDraftSaveFailed => 'Draft could not be saved. Keep this editor open and retry.';

	/// en: 'Yaki Pro'
	String get app_name => 'Yaki Pro';

	/// en: 'Hello World'
	String get hello => 'Hello World';

	/// en: 'Something went wrong !'
	String get somethingWentWrong => 'Something went wrong !';

	/// en: 'Uploading image...'
	String get uploadingImage => 'Uploading image...';

	/// en: 'Error selecting media'
	String get errorSelectingMedia => 'Error selecting media';

	/// en: 'Error uploading media'
	String get errorUploadingMedia => 'Error uploading media';

	/// en: 'Image saved to gallery'
	String get saveImageGallery => 'Image saved to gallery';

	/// en: 'Error saving image'
	String get errorSavingImage => 'Error saving image';

	/// en: 'Video saved to gallery'
	String get saveVideoGallery => 'Video saved to gallery';

	/// en: 'Error saving video'
	String get errorSavingVideo => 'Error saving video';

	/// en: 'Error sharing media'
	String get errorSharingMedia => 'Error sharing media';

	/// en: 'Error copying image'
	String get errorCopyImage => 'Error copying image';

	/// en: 'Image copied to gallery'
	String get copyImageGallery => 'Image copied to gallery';

	/// en: 'Fetching user inbox relays...'
	String get fetchingUserInboxRelays => 'Fetching user inbox relays...';

	/// en: 'Fetching user outbox relays...'
	String get fetchingUserOutboxRelays => 'Fetching user outbox relays...';

	/// en: 'image'
	String get image => 'image';

	/// en: 'video'
	String get video => 'video';

	/// en: 'notes'
	String get notes => 'notes';

	/// en: 'pinned'
	String get pinned => 'pinned';

	/// en: 'replies'
	String get replies => 'replies';

	/// en: 'mentions'
	String get mentions => 'mentions';

	/// en: 'articles'
	String get articles => 'articles';

	/// en: 'curations'
	String get curations => 'curations';

	/// en: 'smart widgets'
	String get smartWidgets => 'smart widgets';

	/// en: 'all'
	String get all => 'all';

	/// en: 'videos'
	String get videos => 'videos';

	/// en: 'pictures'
	String get pictures => 'pictures';

	/// en: 'Open URL'
	String get openUrl => 'Open URL';

	/// en: 'Are you sure you want to open {{url}}?'
	String openUrlDesc({required Object url}) => 'Are you sure you want to open ${url}?';

	/// en: 'Open'
	String get open => 'Open';

	/// en: 'Inaccessible link'
	String get inaccessibleLink => 'Inaccessible link';

	/// en: 'User has been muted'
	String get userHasBeenMuted => 'User has been muted';

	/// en: 'Thread muted'
	String get threadMuted => 'Thread muted';

	/// en: 'User has been unmuted'
	String get userHasBeenUnmuted => 'User has been unmuted';

	/// en: 'Thread unmuted'
	String get threadUnmuted => 'Thread unmuted';

	/// en: 'Comment hidden'
	String get commentHidden => 'Comment hidden';

	/// en: 'See more'
	String get seeMore => 'See more';

	/// en: 'Please set a valid key'
	String get setValidKey => 'Please set a valid key';

	/// en: 'Schedule your post'
	String get scheduleYourPost => 'Schedule your post';

	/// en: 'Choose a date and time to publish this post'
	String get scheduleYourPostDesc => 'Choose a date and time to publish this post';

	/// en: 'Clear'
	String get clear => 'Clear';

	/// en: 'Relay set created'
	String get relaySetCreated => 'Relay set created';

	/// en: 'Error updating relay set'
	String get errorOnUpdatingRelaySet => 'Error updating relay set';

	/// en: 'Error creating relay set'
	String get errorOnCreatingRelaySet => 'Error creating relay set';

	/// en: 'Error generating event'
	String get errorGeneratingEvent => 'Error generating event';

	/// en: 'Relay set deleted'
	String get relaySetDeleted => 'Relay set deleted';

	/// en: 'Error deleting relay set'
	String get errorDeletingRelaySet => 'Error deleting relay set';

	/// en: 'Relays list updated'
	String get relaysListUpdated => 'Relays list updated';

	/// en: 'Error updating relays list'
	String get errorUpdatingRelaysList => 'Error updating relays list';

	/// en: 'Logging in'
	String get loggingIn => 'Logging in';

	/// en: 'Logging out'
	String get loggingOut => 'Logging out';

	/// en: 'You are signed out, but your key could not be removed from this device yet. Reopen the app to try again.'
	String get logoutKeyNotRemoved => 'You are signed out, but your key could not be removed from this device yet. Reopen the app to try again.';

	/// en: 'Disconnecting'
	String get disconnecting => 'Disconnecting';

	/// en: 'Invalid key format'
	String get invalidHexKey => 'Invalid key format';

	/// en: 'Warning'
	String get warning => 'Warning';

	/// en: 'This account has been deleted'
	String get accountDeleted => 'This account has been deleted';

	/// en: 'OK'
	String get ok => 'OK';

	/// en: 'Make sure to back up your wallet before deleting'
	String get deleteWalletConfirmation => 'Make sure to back up your wallet before deleting';

	/// en: 'Cancel'
	String get cancel => 'Cancel';

	/// en: 'Copied'
	String get nwcCopied => 'Copied';

	/// en: 'Delete account'
	String get deleteAccount => 'Delete account';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Type DELETE to confirm account deletion. This action cannot be undone'
	String get deleteAccountDesc => 'Type DELETE to confirm account deletion. This action cannot be undone';

	/// en: 'Your account has been successfully deleted'
	String get deleteAccountMessage => 'Your account has been successfully deleted';

	/// en: 'Exit'
	String get exit => 'Exit';

	/// en: 'Type DELETE'
	String get typeDelete => 'Type DELETE';

	/// en: 'Invalid input'
	String get invalidInput => 'Invalid input';

	/// en: 'Invalid private key'
	String get invalidPrivateKey => 'Invalid private key';

	/// en: 'Fetching relays'
	String get relayingStuff => 'Fetching relays';

	/// en: 'Amber is not installed'
	String get amberNotInstalled => 'Amber is not installed';

	/// en: 'Failed to connect with Amber'
	String get errorAmber => 'Failed to connect with Amber';

	/// en: 'Already logged in'
	String get alreadyLoggedIn => 'Already logged in';

	/// en: 'Logged in'
	String get loggedIn => 'Logged in';

	/// en: 'Could not connect with Amber'
	String get attemptConnectAmber => 'Could not connect with Amber';

	/// en: 'Invalid URL'
	String get invalidUrl => 'Invalid URL';

	/// en: 'Server already exists'
	String get serverExists => 'Server already exists';

	/// en: 'Error adding server'
	String get errorAddingBlossom => 'Error adding server';

	/// en: 'Error selecting server'
	String get errorSelectBlossom => 'Error selecting server';

	/// en: 'Error deleting server'
	String get errorDeleteBlossom => 'Error deleting server';

	/// en: 'Error uploading image'
	String get errorUploadingImage => 'Error uploading image';

	/// en: 'Downloading video'
	String get downloadingVideo => 'Downloading video';

	/// en: 'Copy'
	String get copy => 'Copy';

	/// en: 'Share'
	String get share => 'Share';

	/// en: 'Adjust volume'
	String get adjustVolume => 'Adjust volume';

	/// en: 'Adjust speed'
	String get adjustSpeed => 'Adjust speed';

	/// en: 'Error loading video'
	String get errorLoadingVideo => 'Error loading video';

	/// en: 'Connect to YakiPro'
	String get login_connectToYakiPro => 'Connect to YakiPro';

	/// en: 'Choose how you'd like to sign in'
	String get login_chooseSignInMethod => 'Choose how you\'d like to sign in';

	/// en: 'Decentralized identity'
	String get login_eyebrow => 'Decentralized identity';

	/// en: '✦ Built on Nostr'
	String get login_builtOnNostr => '✦ Built on Nostr';

	/// en: 'Your keys. Your writing. Your audience.'
	String get login_tagline => 'Your keys.\nYour writing.\nYour audience.';

	/// en: 'YakiPro is a creator platform built on the Nostr protocol. No accounts. No servers holding your content. Just your key.'
	String get login_platformDesc => 'YakiPro is a creator platform built on the Nostr protocol.\nNo accounts. No servers holding your content. Just your key.';

	/// en: 'Self-sovereign identity'
	String get login_factSelfSovereign => 'Self-sovereign identity';

	/// en: 'Lightning payments'
	String get login_factLightning => 'Lightning payments';

	/// en: 'Censorship-resistant'
	String get login_factCensorshipResistant => 'Censorship-resistant';

	/// en: 'Relay-redundant'
	String get login_factRelayRedundant => 'Relay-redundant';

	/// en: 'Your key is stored securely on device and never shared.'
	String get login_keyStored => 'Your key is stored securely on device and never shared.';

	/// en: 'Private Key'
	String get login_methodPrivateKey => 'Private Key';

	/// en: 'nsec / npub / hex'
	String get login_methodPrivateKeySub => 'nsec / npub / hex';

	/// en: 'Amber'
	String get login_methodAmber => 'Amber';

	/// en: 'NIP-07 signer'
	String get login_methodAmberSub => 'NIP-07 signer';

	/// en: 'Remote Signer'
	String get login_methodRemoteSigner => 'Remote Signer';

	/// en: 'bunker:// URL'
	String get login_methodRemoteSignerSub => 'bunker:// URL';

	/// en: 'Paste your nsec, npub, or raw hex key to connect. Read-only mode is available with a public key.'
	String get login_keyDesc => 'Paste your nsec, npub, or raw hex key to connect. Read-only mode is available with a public key.';

	/// en: 'nsec1… or npub1… or hex'
	String get login_keyHint => 'nsec1… or npub1… or hex';

	/// en: 'Connect with key →'
	String get login_connectWithKey => 'Connect with key →';

	/// en: 'Paste key'
	String get login_pasteKey => 'Paste key';

	/// en: 'Sign in with Amber, a NIP-07 external signer for Android. Your keys never leave the Amber app.'
	String get login_amberDesc => 'Sign in with Amber, a NIP-07 external signer for Android. Your keys never leave the Amber app.';

	/// en: 'Amber detected'
	String get login_amberDetected => 'Amber detected';

	/// en: 'Connect with Amber →'
	String get login_connectWithAmber => 'Connect with Amber →';

	/// en: 'Connect via a NIP-46 remote signer. Compatible with nsecBunker, Nostr Connect, and similar tools.'
	String get login_bunkerDesc => 'Connect via a NIP-46 remote signer. Compatible with nsecBunker, Nostr Connect, and similar tools.';

	/// en: 'bunker://…'
	String get login_bunkerHint => 'bunker://…';

	/// en: 'Connect via bunker →'
	String get login_connectViaBunker => 'Connect via bunker →';

	/// en: 'Scan this QR with your signer app, or paste a bunker:// URL below.'
	String get login_scanQr => 'Scan this QR with your signer app, or paste a bunker:// URL below.';

	/// en: 'or'
	String get login_or => 'or';

	/// en: 'Connection URL copied'
	String get login_qrUrlCopied => 'Connection URL copied';

	/// en: 'Create an account'
	String get signup_method => 'Create an account';

	/// en: 'Name and picture, nothing else'
	String get signup_methodSub => 'Name and picture, nothing else';

	/// en: 'or sign up'
	String get signup_orSignUp => 'or sign up';

	/// en: 'Pick a name and a picture. A new Nostr key is generated for you on this device.'
	String get signup_desc => 'Pick a name and a picture. A new Nostr key is generated for you on this device.';

	/// en: 'Your name'
	String get signup_nameHint => 'Your name';

	/// en: 'Add picture'
	String get signup_addPicture => 'Add picture';

	/// en: 'Edit picture'
	String get signup_editPicture => 'Edit picture';

	/// en: 'Create account →'
	String get signup_createAccount => 'Create account →';

	/// en: 'Already have a key? Sign in →'
	String get signup_haveAccount => 'Already have a key? Sign in →';

	/// en: 'We couldn't reach YakiPro. Your account is saved on this device. Check your connection and try again.'
	String get login_failed_no_answer => 'We couldn\'t reach YakiPro. Your account is saved on this device. Check your connection and try again.';

	/// en: 'YakiPro didn't accept this sign-in. Your account is saved on this device. Check that its date and time are right, then try again.'
	String get login_failed_refused => 'YakiPro didn\'t accept this sign-in. Your account is saved on this device. Check that its date and time are right, then try again.';

	/// en: 'Your signer didn't answer. Open it, then try again.'
	String get login_failed_signer => 'Your signer didn\'t answer. Open it, then try again.';

	/// en: 'Your session has ended. Your account is still on this device.'
	String get login_session_ended => 'Your session has ended. Your account is still on this device.';

	/// en: 'Sign in again'
	String get login_sign_in_again => 'Sign in again';

	/// en: 'Not connected to YakiPro. Your plan and AI tools are not available right now.'
	String get offline_notice => 'Not connected to YakiPro. Your plan and AI tools are not available right now.';

	/// en: 'Save your key'
	String get save_key_title => 'Save your key';

	/// en: 'This key is your account. We don't have a copy and can't reset it. If you lose it, you lose the account.'
	String get save_key_desc => 'This key is your account. We don\'t have a copy and can\'t reset it. If you lose it, you lose the account.';

	/// en: 'Save the key file'
	String get save_key_file => 'Save the key file';

	/// en: 'Key file saved'
	String get save_key_file_saved => 'Key file saved';

	/// en: 'I saved it, create my account'
	String get save_key_create => 'I saved it, create my account';

	/// en: 'Do it later'
	String get save_key_later => 'Do it later';

	/// en: 'Save your key first'
	String get logout_save_title => 'Save your key first';

	/// en: 'Logging out removes your key from this device. Without it, nobody can open this account again, not even us.'
	String get logout_save_desc => 'Logging out removes your key from this device. Without it, nobody can open this account again, not even us.';

	/// en: 'Your secret key'
	String get logout_save_key => 'Your secret key';

	/// en: 'Opens your account in YakiPro and other Nostr apps'
	String get logout_save_key_desc => 'Opens your account in YakiPro and other Nostr apps';

	/// en: '1 wallet connection'
	String get logout_save_wallet => '1 wallet connection';

	/// en: '{{count}} wallet connections'
	String logout_save_wallets({required Object count}) => '${count} wallet connections';

	/// en: 'Anyone who has them can spend your funds'
	String get logout_save_wallets_desc => 'Anyone who has them can spend your funds';

	/// en: 'Save the backup file'
	String get logout_save_file => 'Save the backup file';

	/// en: 'Backup file saved'
	String get logout_save_file_saved => 'Backup file saved';

	/// en: 'I have the file, log out'
	String get logout_save_confirm => 'I have the file, log out';

	/// en: 'I have the file, change user'
	String get logout_save_change => 'I have the file, change user';

	/// en: 'I already have my key'
	String get logout_save_have_key => 'I already have my key';

	/// en: 'Your key stays in Amber. To come back, log in with Amber again.'
	String get logout_amber_desc => 'Your key stays in Amber. To come back, log in with Amber again.';

	/// en: 'Your key stays in your remote signer. To come back, connect it again.'
	String get logout_signer_desc => 'Your key stays in your remote signer. To come back, connect it again.';

	/// en: 'Your key is not on this device. To come back, log in with Google again.'
	String get logout_google_desc => 'Your key is not on this device. To come back, log in with Google again.';

	/// en: 'YakiPro backup. Keep this file private: anyone who has it can use your account and spend from your wallets.'
	String get backup_file_note => 'YakiPro backup. Keep this file private: anyone who has it can use your account and spend from your wallets.';

	/// en: 'The file could not be saved. Please try again.'
	String get backup_failed => 'The file could not be saved. Please try again.';

	/// en: 'Login with Google'
	String get loginWithGoogle => 'Login with Google';

	/// en: 'Recover via Google'
	String get recoverWithGoogle => 'Recover via Google';

	/// en: 'Manage'
	String get settings_manage_google => 'Manage';

	/// en: 'Manage Google sign-in'
	String get googleManageTitle => 'Manage Google sign-in';

	/// en: 'Recover your private key or unlink your account.'
	String get googleManageDesc => 'Recover your private key or unlink your account.';

	/// en: 'Recover'
	String get googleManageRecover => 'Recover';

	/// en: 'Reconstruct your private key from the shards held by operators.'
	String get googleManageRecoverDesc => 'Reconstruct your private key from the shards held by operators.';

	/// en: 'Unlink'
	String get googleManageUnlink => 'Unlink';

	/// en: 'Remove this account from the central. Sign back in with your private key.'
	String get googleManageUnlinkDesc => 'Remove this account from the central. Sign back in with your private key.';

	/// en: 'Unlink account'
	String get pomUnlinkTitle => 'Unlink account';

	/// en: 'First recover your private key and copy it — you'll need it to sign back in after unlinking.'
	String get pomUnlinkIntro => 'First recover your private key and copy it — you\'ll need it to sign back in after unlinking.';

	/// en: 'I've saved my key — continue'
	String get pomUnlinkContinue => 'I\'ve saved my key — continue';

	/// en: 'Unlink this account?'
	String get pomUnlinkConfirmTitle => 'Unlink this account?';

	/// en: 'Your account will be removed from {{host}}. You'll be signed out and must sign back in with your private key.'
	String pomUnlinkConfirmDesc({required Object host}) => 'Your account will be removed from ${host}. You\'ll be signed out and must sign back in with your private key.';

	/// en: 'Unlink'
	String get pomUnlinkConfirmAction => 'Unlink';

	/// en: 'Unlinking your account…'
	String get pomUnlinkProgress => 'Unlinking your account…';

	/// en: 'Account unlinked. You've been signed out.'
	String get pomUnlinkSuccess => 'Account unlinked. You\'ve been signed out.';

	/// en: 'Couldn't unlink your account. Please try again.'
	String get pomUnlinkFailed => 'Couldn\'t unlink your account. Please try again.';

	/// en: 'Sign in with Google'
	String get pomSignInWithGoogle => 'Sign in with Google';

	/// en: 'Sign in using your Google account via the Pomegranate protocol'
	String get pomLoginDesc => 'Sign in using your Google account via the Pomegranate protocol';

	/// en: 'Authenticating with Google…'
	String get pomAuthenticating => 'Authenticating with Google…';

	/// en: 'Checking account…'
	String get pomCheckingAccount => 'Checking account…';

	/// en: 'Creating account…'
	String get pomCreatingAccount => 'Creating account…';

	/// en: 'Save your private key'
	String get pomNewAccountTitle => 'Save your private key';

	/// en: 'Your private key has been generated. Save it securely before creating your account.'
	String get pomSaveKeyDesc => 'Your private key has been generated. Save it securely before creating your account.';

	/// en: 'Create Account'
	String get pomCreateAccount => 'Create Account';

	/// en: 'Google session expired. Please try again.'
	String get pomTokenExpired => 'Google session expired. Please try again.';

	/// en: 'Account confirmation timed out. Please try again.'
	String get pomAccountTimeout => 'Account confirmation timed out. Please try again.';

	/// en: 'Private key copied'
	String get pomKeyCopied => 'Private key copied';

	/// en: 'Recover Private Key'
	String get pomRecoverTitle => 'Recover Private Key';

	/// en: 'Connect to operator servers to recover your private key. You need {{threshold}} of {{total}} shards.'
	String pomRecoverDesc({required Object threshold, required Object total}) => 'Connect to operator servers to recover your private key. You need ${threshold} of ${total} shards.';

	/// en: 'Recover shard'
	String get pomRecoverShard => 'Recover shard';

	/// en: 'Shard collected'
	String get pomShardCollected => 'Shard collected';

	/// en: '{{collected}}/{{threshold}} shards collected'
	String pomShardsProgress({required Object collected, required Object threshold}) => '${collected}/${threshold} shards collected';

	/// en: 'Private key recovered'
	String get pomRecoverSuccess => 'Private key recovered';

	/// en: 'Identity central'
	String get pomServerTitle => 'Identity central';

	/// en: 'Your account lives on this central. You can use ours, another provider, or your own.'
	String get pomServerDesc => 'Your account lives on this central. You can use ours, another provider, or your own.';

	/// en: 'Default'
	String get pomServerDefault => 'Default';

	/// en: 'Suggested'
	String get pomServerSuggested => 'Suggested';

	/// en: 'Custom'
	String get pomServerCustom => 'Custom';

	/// en: 'https://auth.example.com'
	String get pomServerCustomHint => 'https://auth.example.com';

	/// en: 'Enter a valid https:// address'
	String get pomServerInvalid => 'Enter a valid https:// address';

	/// en: 'Change'
	String get pomServerChange => 'Change';

	/// en: 'Choose your identity'
	String get pomFoundElsewhereTitle => 'Choose your identity';

	/// en: 'This Google account already has identities set up. Connect to one of them, or create another.'
	String get pomFoundElsewhereDesc => 'This Google account already has identities set up. Connect to one of them, or create another.';

	/// en: 'Not you?'
	String get pomNotYou => 'Not you?';

	/// en: 'Set up a different identity'
	String get pomNotYouDesc => 'Set up a different identity';

	/// en: 'Looking for an existing account…'
	String get pomSearchingSetup => 'Looking for an existing account…';

	/// en: 'Choose your key'
	String get pomKeyChoiceTitle => 'Choose your key';

	/// en: 'This key is your Nostr identity. It is split across the operator servers so it can be recovered.'
	String get pomKeyChoiceDesc => 'This key is your Nostr identity. It is split across the operator servers so it can be recovered.';

	/// en: 'Generate a new key'
	String get pomKeyGenerate => 'Generate a new key';

	/// en: 'Recommended. Creates a brand new identity.'
	String get pomKeyGenerateDesc => 'Recommended. Creates a brand new identity.';

	/// en: 'Use my own key'
	String get pomKeyOwn => 'Use my own key';

	/// en: 'Import an existing nsec or hex private key.'
	String get pomKeyOwnDesc => 'Import an existing nsec or hex private key.';

	/// en: 'nsec1… or 64-character hex'
	String get pomKeyOwnHint => 'nsec1… or 64-character hex';

	/// en: 'Not a valid nsec or hex private key'
	String get pomKeyInvalid => 'Not a valid nsec or hex private key';

	/// en: 'This key already has a Nostr identity. Shards of it will be stored with {{count}} operator servers.'
	String pomKeyExistingWarning({required Object count}) => 'This key already has a Nostr identity. Shards of it will be stored with ${count} operator servers.';

	/// en: 'Continue'
	String get pomContinue => 'Continue';

	/// en: 'Export to file'
	String get pomExportKey => 'Export to file';

	/// en: 'Could not export the key'
	String get pomExportError => 'Could not export the key';

	/// en: 'Advanced options'
	String get pomAdvancedOptions => 'Advanced options';

	/// en: 'Operators'
	String get pomOperatorsTitle => 'Operators';

	/// en: 'Your key is split across these servers. None of them can use it alone, and you can recover it from any few of them.'
	String get pomOperatorsDesc => 'Your key is split across these servers. None of them can use it alone, and you can recover it from any few of them.';

	/// en: 'Add operator URL'
	String get pomOperatorAddHint => 'Add operator URL';

	/// en: 'Add'
	String get pomOperatorAdd => 'Add';

	/// en: 'Recommended'
	String get pomOperatorRecommended => 'Recommended';

	/// en: 'Enter a valid https:// address'
	String get pomOperatorInvalid => 'Enter a valid https:// address';

	/// en: 'That operator is already in the list'
	String get pomOperatorDuplicate => 'That operator is already in the list';

	/// en: 'Signing threshold'
	String get pomThresholdTitle => 'Signing threshold';

	/// en: 'of {{total}} operators must agree to sign'
	String pomThresholdDesc({required Object total}) => 'of ${total} operators must agree to sign';

	/// en: 'Preparing key'
	String get pomStepPreparingKey => 'Preparing key';

	/// en: 'Splitting secret'
	String get pomStepSplittingSecret => 'Splitting secret';

	/// en: 'Registering with {{host}}'
	String pomStepRegisteringCentral({required Object host}) => 'Registering with ${host}';

	/// en: 'Registering with {{host}}'
	String pomStepRegisteringOperator({required Object host}) => 'Registering with ${host}';

	/// en: 'Publishing setup'
	String get pomStepPublishingSetup => 'Publishing setup';

	/// en: 'Confirming account'
	String get pomStepConfirmingAccount => 'Confirming account';

	/// en: 'Signing you in'
	String get pomStepSigningIn => 'Signing you in';

	/// en: 'Looking for your account'
	String get pomStepFindingAccount => 'Looking for your account';

	/// en: 'Setting up your account'
	String get pomSettingUpTitle => 'Setting up your account';

	/// en: 'Hang on there'
	String get pomSigningInTitle => 'Hang on there';

	/// en: 'Something went wrong'
	String get pomSetupFailedTitle => 'Something went wrong';

	/// en: 'Welcome back'
	String get pomWelcomeBack => 'Welcome back';

	/// en: 'Analytics'
	String get nav_analytics => 'Analytics';

	/// en: 'Content'
	String get nav_content => 'Content';

	/// en: 'Media'
	String get nav_media => 'Media';

	/// en: 'Subscription plans'
	String get nav_plans => 'Subscription plans';

	/// en: 'Plans'
	String get plans_tab => 'Plans';

	/// en: 'Manage subs'
	String get manage_subs_tab => 'Manage subs';

	/// en: 'Payment providers'
	String get plans_payment_providers => 'Payment providers';

	/// en: 'Received fiat'
	String get plans_fiat_stripe => 'Received fiat';

	/// en: 'Connect Stripe'
	String get plans_connect_stripe => 'Connect Stripe';

	/// en: 'Manage account'
	String get plans_stripe_dashboard => 'Manage account';

	/// en: 'Finish Setup'
	String get plans_finish_setup => 'Finish Setup';

	/// en: 'Failed to get setup link. Please try again.'
	String get plans_finish_setup_failed => 'Failed to get setup link. Please try again.';

	/// en: 'Received lightning'
	String get plans_lightning => 'Received lightning';

	/// en: 'Accept SATS payments'
	String get plans_lightning_subtitle => 'Accept SATS payments';

	/// en: 'Pricing tiers'
	String get plans_pricing_tiers => 'Pricing tiers';

	/// en: 'Save'
	String get plans_save => 'Save';

	/// en: 'Plans saved successfully'
	String get plans_save_success => 'Plans saved successfully';

	/// en: 'Failed to save plans'
	String get plans_save_failed => 'Failed to save plans';

	/// en: 'Your current plans couldn't be loaded, so nothing was changed. Check your connection and try again.'
	String get plans_not_loaded => 'Your current plans couldn\'t be loaded, so nothing was changed. Check your connection and try again.';

	/// en: 'Your Lightning prices couldn't be loaded'
	String get plans_lightning_not_loaded => 'Your Lightning prices couldn\'t be loaded';

	/// en: 'Your card prices couldn't be loaded'
	String get plans_fiat_not_loaded => 'Your card prices couldn\'t be loaded';

	/// en: 'Your subscribe page isn't up to date yet. Tap Save to try again.'
	String get plans_not_published => 'Your subscribe page isn\'t up to date yet. Tap Save to try again.';

	/// en: 'Delete tier?'
	String get plans_delete_title => 'Delete tier?';

	/// en: 'This will permanently remove the pricing tier. Existing subscribers keep their plan.'
	String get plans_delete_desc => 'This will permanently remove the pricing tier. Existing subscribers keep their plan.';

	/// en: 'Delete'
	String get plans_delete_confirm => 'Delete';

	/// en: 'Add'
	String get plans_add => 'Add';

	/// en: 'Name'
	String get plans_name => 'Name';

	/// en: 'Amount'
	String get plans_amount => 'Amount';

	/// en: 'Discount %'
	String get plans_discount => 'Discount %';

	/// en: 'Interval'
	String get plans_interval => 'Interval';

	/// en: 'week'
	String get plans_interval_week => 'week';

	/// en: 'month'
	String get plans_interval_month => 'month';

	/// en: '3 months'
	String get plans_interval_3_months => '3 months';

	/// en: '6 months'
	String get plans_interval_6_months => '6 months';

	/// en: 'year'
	String get plans_interval_year => 'year';

	/// en: 'No pricing tiers yet'
	String get plans_no_tiers => 'No pricing tiers yet';

	/// en: 'No payment methods enabled'
	String get plans_no_methods => 'No payment methods enabled';

	/// en: 'Enable Fiat or Lightning above to start creating subscription tiers.'
	String get plans_no_methods_desc => 'Enable Fiat or Lightning above to start creating subscription tiers.';

	/// en: 'Lightning subscribers manage their own renewals manually.'
	String get plans_lightning_note => 'Lightning subscribers manage their own renewals manually.';

	/// en: 'Connect Stripe'
	String get plans_connect_stripe_title => 'Connect Stripe';

	/// en: 'Select your country to set up your Stripe account.'
	String get plans_connect_stripe_desc => 'Select your country to set up your Stripe account.';

	/// en: 'Country'
	String get plans_country => 'Country';

	/// en: 'Connect'
	String get plans_connect => 'Connect';

	/// en: '/ {{interval}}'
	String plans_per_interval({required Object interval}) => '/ ${interval}';

	/// en: '{{percent}}% off'
	String plans_discount_off({required Object percent}) => '${percent}% off';

	/// en: 'Subscriber Management'
	String get plans_subscriber_mgmt => 'Subscriber Management';

	/// en: 'Settings'
	String get nav_settings => 'Settings';

	/// en: 'Subscribers'
	String get nav_subscribers => 'Subscribers';

	/// en: 'Premium relays'
	String get relays_title => 'Premium relays';

	/// en: 'New relays'
	String get relays_new_btn => 'New relays';

	/// en: 'No premium relays found'
	String get relays_empty => 'No premium relays found';

	/// en: 'Premium Relays (NIP-63)'
	String get relays_premium_relays => 'Premium Relays (NIP-63)';

	/// en: 'No premium relays found'
	String get relays_no_premium => 'No premium relays found';

	/// en: 'Already added'
	String get relays_added => 'Already added';

	/// en: 'Add relay'
	String get relays_add => 'Add relay';

	/// en: 'Join'
	String get relays_join => 'Join';

	/// en: 'Allow delegation'
	String get relays_allow_delegation => 'Allow delegation';

	/// en: 'Delegated'
	String get relays_delegated => 'Delegated';

	/// en: 'subscription not supported'
	String get relays_not_supported => 'subscription not supported';

	/// en: 'Request to join relay'
	String get relays_join_title => 'Request to join relay';

	/// en: 'An invitation code is required, ask a member to get it for you'
	String get relays_join_desc => 'An invitation code is required, ask a member to get it for you';

	/// en: 'Invitation code'
	String get relays_invite_code => 'Invitation code';

	/// en: 'Join relay'
	String get relays_join_btn => 'Join relay';

	/// en: 'Relay added successfully'
	String get relays_add_success => 'Relay added successfully';

	/// en: 'Failed to add relay'
	String get relays_add_failed => 'Failed to add relay';

	/// en: 'Failed to join relay'
	String get relays_join_failed => 'Failed to join relay';

	/// en: 'Delegation allowed'
	String get relays_delegation_success => 'Delegation allowed';

	/// en: 'Failed to allow delegation'
	String get relays_delegation_failed => 'Failed to allow delegation';

	/// en: 'Remove relay?'
	String get relays_remove_title => 'Remove relay?';

	/// en: 'This will remove the relay from your list.'
	String get relays_remove_desc => 'This will remove the relay from your list.';

	/// en: 'Remove'
	String get relays_remove_confirm => 'Remove';

	/// en: 'Failed to remove relay'
	String get relays_remove_failed => 'Failed to remove relay';

	/// en: 'Recommended'
	String get relays_featured_badge => 'Recommended';

	/// en: 'Yakihonne Premium'
	String get relays_featured_title => 'Yakihonne Premium';

	/// en: 'Delegate relay access to Yakihonne and your paying subscribers are handled automatically. Your keys stay yours.'
	String get relays_featured_desc => 'Delegate relay access to Yakihonne and your paying subscribers are handled automatically. Your keys stay yours.';

	/// en: 'Join relay'
	String get relays_featured_join => 'Join relay';

	/// en: 'Setting up…'
	String get relays_featured_joining => 'Setting up…';

	/// en: 'Active'
	String get relays_featured_active => 'Active';

	/// en: 'Premium relay is ready'
	String get relays_featured_success => 'Premium relay is ready';

	/// en: 'Setup failed, please try again'
	String get relays_featured_failed => 'Setup failed, please try again';

	/// en: 'Heads up!'
	String get subs_delegated_setup_title => 'Heads up!';

	/// en: 'You have payment methods enabled, make sure to allow auto-management so people can subscribe automatically'
	String get subs_delegated_setup_desc => 'You have payment methods enabled, make sure to allow auto-management so people can subscribe automatically';

	/// en: 'Allow auto-management'
	String get subs_delegated_setup_btn => 'Allow auto-management';

	/// en: 'Delegated'
	String get subs_tab_delegated => 'Delegated';

	/// en: 'Direct'
	String get subs_tab_direct => 'Direct';

	/// en: 'Payments'
	String get subs_tab_payments => 'Payments';

	/// en: 'Skip'
	String get subs_tour_skip => 'Skip';

	/// en: 'Previous'
	String get subs_tour_previous => 'Previous';

	/// en: 'Next'
	String get subs_tour_next => 'Next';

	/// en: 'Got it'
	String get subs_tour_done => 'Got it';

	/// en: 'Premium posts need a premium relay'
	String get subs_tour_relay_title => 'Premium posts need a premium relay';

	/// en: 'Only relays with the crown can hold them.'
	String get subs_tour_relay_subtitle => 'Only relays with the crown can hold them.';

	/// en: 'Most need an invite'
	String get subs_tour_invite_title => 'Most need an invite';

	/// en: 'Tap Join relay and paste the operator's code.'
	String get subs_tour_invite_subtitle => 'Tap Join relay and paste the operator\'s code.';

	/// en: 'You're already in ours'
	String get subs_tour_autojoin_title => 'You\'re already in ours';

	/// en: 'Your plan joins you automatically. Nothing to do.'
	String get subs_tour_autojoin_subtitle => 'Your plan joins you automatically. Nothing to do.';

	/// en: 'Allow delegation once'
	String get subs_tour_delegation_title => 'Allow delegation once';

	/// en: 'After that, subscribers are added and removed for you.'
	String get subs_tour_delegation_subtitle => 'After that, subscribers are added and removed for you.';

	/// en: 'Three views of your subscribers'
	String get subs_tour_tabs_title => 'Three views of your subscribers';

	/// en: 'Who paid, who you comped, and what you earned.'
	String get subs_tour_tabs_subtitle => 'Who paid, who you comped, and what you earned.';

	/// en: 'Join relay'
	String get subs_tour_mock_join_relay => 'Join relay';

	/// en: 'Member'
	String get subs_tour_mock_member => 'Member';

	/// en: 'Invitation code'
	String get subs_tour_mock_invitation_code => 'Invitation code';

	/// en: 'Your subscribers'
	String get subs_tour_mock_your_subscribers => 'Your subscribers';

	/// en: 'added for you'
	String get subs_tour_mock_added_for_you => 'added for you';

	/// en: 'Active'
	String get subs_tour_mock_active => 'Active';

	/// en: 'Canceling'
	String get subs_tour_mock_canceling => 'Canceling';

	/// en: 'No payments yet. Subscriber payments will appear here.'
	String get subs_payments_empty => 'No payments yet. Subscriber payments will appear here.';

	/// en: 'Amount'
	String get subs_payment_amount => 'Amount';

	/// en: 'Subscription'
	String get subs_payment_subscription => 'Subscription';

	/// en: 'Payment method'
	String get subs_payment_method => 'Payment method';

	/// en: 'Renews on'
	String get subs_payment_renews_on => 'Renews on';

	/// en: 'Cancels on'
	String get subs_payment_cancels_on => 'Cancels on';

	/// en: 'Last paid'
	String get subs_payment_last_paid => 'Last paid';

	/// en: 'Paid by'
	String get subs_payment_paid_by => 'Paid by';

	/// en: 'Details'
	String get subs_details => 'Details';

	/// en: 'Paid invoices'
	String get subs_payment_invoices => 'Paid invoices';

	/// en: 'No delegated subscribers yet. They will appear here once they join via relay.'
	String get subs_delegated_empty => 'No delegated subscribers yet. They will appear here once they join via relay.';

	/// en: 'Direct subscribers'
	String get subs_direct_title => 'Direct subscribers';

	/// en: 'No direct subscribers yet. Add someone to grant them direct access.'
	String get subs_direct_empty => 'No direct subscribers yet. Add someone to grant them direct access.';

	/// en: 'Remove subscriber?'
	String get subs_remove_title => 'Remove subscriber?';

	/// en: 'This will revoke their direct access.'
	String get subs_remove_desc => 'This will revoke their direct access.';

	/// en: 'Remove'
	String get subs_remove_confirm => 'Remove';

	/// en: 'Failed to remove subscriber.'
	String get subs_remove_failed => 'Failed to remove subscriber.';

	/// en: 'Add Direct Subscriber'
	String get subs_add_title => 'Add Direct Subscriber';

	/// en: 'Search by name, npub, or hex pubkey'
	String get subs_add_hint => 'Search by name, npub, or hex pubkey';

	/// en: 'No users found.'
	String get subs_no_results => 'No users found.';

	/// en: 'Add'
	String get subs_add_btn => 'Add';

	/// en: 'Failed to add subscriber.'
	String get subs_add_failed => 'Failed to add subscriber.';

	/// en: 'My published content'
	String get content_title => 'My published content';

	/// en: 'Manage your published content'
	String get content_subtitle => 'Manage your published content';

	/// en: 'Notes'
	String get content_tab_notes => 'Notes';

	/// en: 'Articles'
	String get content_tab_articles => 'Articles';

	/// en: 'Published'
	String get content_filter_published => 'Published';

	/// en: 'Drafts'
	String get content_filter_drafts => 'Drafts';

	/// en: 'Published'
	String get content_filter_live => 'Published';

	/// en: 'Scheduled'
	String get content_filter_scheduled => 'Scheduled';

	/// en: 'Premium'
	String get content_filter_premium => 'Premium';

	/// en: 'No notes found'
	String get content_empty_notes => 'No notes found';

	/// en: 'No published articles found'
	String get content_empty_articles => 'No published articles found';

	/// en: 'No drafts found'
	String get content_empty_drafts => 'No drafts found';

	/// en: 'All content loaded'
	String get content_all_loaded => 'All content loaded';

	/// en: 'Copy ID'
	String get content_copy_id => 'Copy ID';

	/// en: 'Copy content'
	String get content_copy_content => 'Copy content';

	/// en: 'Copy link'
	String get content_copy_link => 'Copy link';

	/// en: 'Share'
	String get content_share => 'Share';

	/// en: 'Delete note'
	String get content_delete_note => 'Delete note';

	/// en: 'Delete article'
	String get content_delete_article => 'Delete article';

	/// en: 'Delete draft'
	String get content_delete_draft => 'Delete draft';

	/// en: 'Delete note?'
	String get content_delete_note_title => 'Delete note?';

	/// en: 'Delete article?'
	String get content_delete_article_title => 'Delete article?';

	/// en: 'Delete draft?'
	String get content_delete_draft_title => 'Delete draft?';

	/// en: 'This will publish a deletion event. The note may still appear on some relays.'
	String get content_delete_note_desc => 'This will publish a deletion event. The note may still appear on some relays.';

	/// en: 'This will publish a deletion event. The article may still appear on some relays.'
	String get content_delete_article_desc => 'This will publish a deletion event. The article may still appear on some relays.';

	/// en: 'This will publish a deletion event. The draft may still appear on some relays.'
	String get content_delete_draft_desc => 'This will publish a deletion event. The draft may still appear on some relays.';

	/// en: 'This will publish a deletion event and erase the article content, AI discussion, and Second Reader feedback for this draft. The draft may still appear on some relays.'
	String get article_editor_delete_draft_desc => 'This will publish a deletion event and erase the article content, AI discussion, and Second Reader feedback for this draft. The draft may still appear on some relays.';

	/// en: 'Your unsaved changes, the AI discussion and the Second Reader feedback will be erased. The article goes back to its last saved version.'
	String get article_editor_discard_changes_desc => 'Your unsaved changes, the AI discussion and the Second Reader feedback will be erased. The article goes back to its last saved version.';

	/// en: 'Note deleted'
	String get content_note_deleted => 'Note deleted';

	/// en: 'Article deleted'
	String get content_article_deleted => 'Article deleted';

	/// en: 'Draft deleted'
	String get content_draft_deleted => 'Draft deleted';

	/// en: 'Failed to delete'
	String get content_delete_failed => 'Failed to delete';

	/// en: 'ID copied'
	String get content_id_copied => 'ID copied';

	/// en: 'Content copied'
	String get content_content_copied => 'Content copied';

	/// en: 'Link copied'
	String get content_link_copied => 'Link copied';

	/// en: 'Premium'
	String get content_premium => 'Premium';

	/// en: 'Loading content...'
	String get content_loading => 'Loading content...';

	/// en: 'Unsupported event'
	String get content_unsupported_kind => 'Unsupported event';

	/// en: 'Published'
	String get article_detail_published => 'Published';

	/// en: 'Draft'
	String get article_detail_draft => 'Draft';

	/// en: '{{minutes}} min read'
	String article_detail_reading_time({required Object minutes}) => '${minutes} min read';

	/// en: 'No content available.'
	String get article_detail_no_content => 'No content available.';

	/// en: 'Share article'
	String get article_detail_share => 'Share article';

	/// en: 'Copy link'
	String get article_detail_copy_link => 'Copy link';

	/// en: 'Link copied'
	String get article_detail_link_copied => 'Link copied';

	/// en: 'Open in browser'
	String get article_detail_open_in_browser => 'Open in browser';

	/// en: 'Settings'
	String get drawer_settings => 'Settings';

	/// en: 'Yaki Points'
	String get drawer_yaki_points => 'Yaki Points';

	/// en: 'Yaki Points'
	String get points_title => 'Yaki Points';

	/// en: 'Your Points'
	String get points_your_points => 'Your Points';

	/// en: 'XP'
	String get points_xp => 'XP';

	/// en: 'Level'
	String get points_level => 'Level';

	/// en: 'Level {{level}}'
	String points_level_value({required Object level}) => 'Level ${level}';

	/// en: 'to next level'
	String get points_next_level => 'to next level';

	/// en: 'Tiers'
	String get points_tiers => 'Tiers';

	/// en: 'Current'
	String get points_current_tier => 'Current';

	/// en: 'One-time Rewards'
	String get points_one_time_rewards => 'One-time Rewards';

	/// en: 'Recurring Rewards'
	String get points_repeated_rewards => 'Recurring Rewards';

	/// en: 'Completed'
	String get points_completed => 'Completed';

	/// en: 'On cooldown'
	String get points_on_cooldown => 'On cooldown';

	/// en: 'XP'
	String get points_xp_suffix => 'XP';

	/// en: 'Failed to load points. Pull to refresh.'
	String get points_error => 'Failed to load points. Pull to refresh.';

	/// en: 'No points data available.'
	String get points_empty => 'No points data available.';

	/// en: 'What's this?'
	String get points_whats_this => 'What\'s this?';

	/// en: 'Consumed points'
	String get points_consumed_points => 'Consumed points';

	/// en: 'Points'
	String get points_points => 'Points';

	/// en: 'min'
	String get points_min => 'min';

	/// en: 'Gain'
	String get points_gain => 'Gain';

	/// en: 'for {{name}}'
	String points_for_name({required Object name}) => 'for ${name}';

	/// en: 'Last gained: {{date}}'
	String points_last_gained({required Object date}) => 'Last gained: ${date}';

	/// en: 'Attempts remained '
	String get points_attempts_remained => 'Attempts remained ';

	/// en: 'Level {{number}}'
	String points_level_number({required Object number}) => 'Level ${number}';

	/// en: '{{number}} levels required'
	String points_levels_required({required Object number}) => '${number} levels required';

	/// en: 'Unlocked'
	String get points_unlocked => 'Unlocked';

	/// en: 'Locked'
	String get points_locked => 'Locked';

	/// en: 'Got it!'
	String get points_got_it => 'Got it!';

	/// en: '{{number}} remaining'
	String points_remaining({required Object number}) => '${number} remaining';

	/// en: 'Redeem a subscription plan'
	String get points_perks1 => 'Redeem a subscription plan';

	/// en: 'Spend your points to unlock Basic or Premium subscription plans and their perks.'
	String get points_perks_desc1 => 'Spend your points to unlock Basic or Premium subscription plans and their perks.';

	/// en: 'Publish paid notes'
	String get points_perks2 => 'Publish paid notes';

	/// en: 'Cover the fee for a paid note with your points instead of paying in SATs.'
	String get points_perks_desc2 => 'Cover the fee for a paid note with your points instead of paying in SATs.';

	/// en: 'Redeem points for SATs'
	String get points_perks3 => 'Redeem points for SATs';

	/// en: 'Request a redeem code once you're eligible and cash it out to your lightning address.'
	String get points_perks_desc3 => 'Request a redeem code once you\'re eligible and cash it out to your lightning address.';

	/// en: 'Yakihonne's Consumable Points'
	String get points_consumable_title => 'Yakihonne\'s Consumable Points';

	/// en: 'Your points are consumable and can be spent across the platform. Here's what you can do with them:'
	String get points_consumable_desc => 'Your points are consumable and can be spent across the platform. Here\'s what you can do with them:';

	/// en: 'Start earning and make the most of your Yaki Points 🎉'
	String get points_start_earning => 'Start earning and make the most of your Yaki Points 🎉';

	/// en: 'Redeem Codes'
	String get points_redeem_codes => 'Redeem Codes';

	/// en: 'Request Code'
	String get points_request_code => 'Request Code';

	/// en: 'Log in to your Yaki Chest to create a redeem code'
	String get points_request_login => 'Log in to your Yaki Chest to create a redeem code';

	/// en: 'Your available points are not enough to create a redeem code'
	String get points_insufficient_code => 'Your available points are not enough to create a redeem code';

	/// en: 'You've reached the limit for creating redeem codes right now'
	String get points_request_limit => 'You\'ve reached the limit for creating redeem codes right now';

	/// en: 'No codes yet'
	String get points_no_codes => 'No codes yet';

	/// en: 'Use'
	String get points_code_use => 'Use';

	/// en: 'redeemed'
	String get points_code_used => 'redeemed';

	/// en: 'unused'
	String get points_code_unused => 'unused';

	/// en: 'Enter lightning address to receive sats'
	String get points_enter_lightning => 'Enter lightning address to receive sats';

	/// en: 'Sats sent successfully'
	String get points_redeem_success => 'Sats sent successfully';

	/// en: 'Code requested'
	String get points_request_success => 'Code requested';

	/// en: 'Receive Sats'
	String get points_redeem_action => 'Receive Sats';

	/// en: 'Failed to redeem code'
	String get points_redeem_error => 'Failed to redeem code';

	/// en: 'Failed to request code'
	String get points_request_error => 'Failed to request code';

	/// en: 'Premium'
	String get drawer_premium_badge => 'Premium';

	/// en: 'points'
	String get drawer_points_label => 'points';

	/// en: 'Free trial'
	String get trial_banner_label => 'Free trial';

	/// en: '1 day'
	String get trial_banner_one_day => '1 day';

	/// en: '{{days}} days'
	String trial_banner_days({required Object days}) => '${days} days';

	/// en: 'left'
	String get trial_banner_left => 'left';

	/// en: 'Upgrade'
	String get trial_banner_upgrade => 'Upgrade';

	/// en: 'Upgrade now'
	String get trial_upgrade_now => 'Upgrade now';

	/// en: 'Basic'
	String get drawer_plan_basic => 'Basic';

	/// en: 'Media'
	String get media_title => 'Media';

	/// en: 'All servers'
	String get media_all_servers => 'All servers';

	/// en: 'No Blossom servers configured'
	String get media_no_servers => 'No Blossom servers configured';

	/// en: 'Add a Blossom server in Settings to start managing your media.'
	String get media_no_servers_desc => 'Add a Blossom server in Settings to start managing your media.';

	/// en: 'Use the YakiPro Blossom server'
	String get media_yakipro_server_title => 'Use the YakiPro Blossom server';

	/// en: 'Your plan includes blossom.yakihonne.com. Add it and make it your default upload server.'
	String get media_yakipro_server_desc => 'Your plan includes blossom.yakihonne.com. Add it and make it your default upload server.';

	/// en: 'Add'
	String get media_yakipro_server_action => 'Add';

	/// en: 'No media found'
	String get media_empty => 'No media found';

	/// en: 'Upload'
	String get media_upload => 'Upload';

	/// en: 'Consumed storage'
	String get media_consumed_storage => 'Consumed storage';

	/// en: 'Search by type or hash...'
	String get media_search_hint => 'Search by type or hash...';

	/// en: 'Grid view'
	String get media_grid_view => 'Grid view';

	/// en: 'List view'
	String get media_list_view => 'List view';

	/// en: 'Upload media'
	String get media_upload_title => 'Upload media';

	/// en: 'Tap to select a file'
	String get media_pick_file => 'Tap to select a file';

	/// en: 'Video selected'
	String get media_video_selected => 'Video selected';

	/// en: 'Upload to'
	String get media_servers_label => 'Upload to';

	/// en: 'Uploading...'
	String get media_uploading => 'Uploading...';

	/// en: 'Upload successful'
	String get media_upload_success => 'Upload successful';

	/// en: 'Upload failed'
	String get media_upload_failed => 'Upload failed';

	/// en: 'Delete file?'
	String get media_delete_title => 'Delete file?';

	/// en: 'This will remove the file from the selected server(s).'
	String get media_delete_desc => 'This will remove the file from the selected server(s).';

	/// en: 'File deleted'
	String get media_delete_success => 'File deleted';

	/// en: 'Failed to delete'
	String get media_delete_failed => 'Failed to delete';

	/// en: 'File mirrored'
	String get media_mirror_success => 'File mirrored';

	/// en: 'Failed to mirror'
	String get media_mirror_failed => 'Failed to mirror';

	/// en: 'Mirroring...'
	String get media_mirroring => 'Mirroring...';

	/// en: 'Copy URL'
	String get media_copy_url => 'Copy URL';

	/// en: 'Copy hash'
	String get media_copy_hash => 'Copy hash';

	/// en: 'View'
	String get media_view => 'View';

	/// en: 'Download'
	String get media_download => 'Download';

	/// en: 'Mirror'
	String get media_mirror => 'Mirror';

	/// en: 'Delete'
	String get media_delete => 'Delete';

	/// en: 'URL copied'
	String get media_url_copied => 'URL copied';

	/// en: 'Hash copied'
	String get media_hash_copied => 'Hash copied';

	/// en: 'Saved to gallery'
	String get media_download_success => 'Saved to gallery';

	/// en: 'Download failed'
	String get media_download_failed => 'Download failed';

	/// en: 'Failed to sign request'
	String get media_encryption_failed => 'Failed to sign request';

	/// en: 'Type'
	String get media_meta_type => 'Type';

	/// en: 'Hash'
	String get media_meta_hash => 'Hash';

	/// en: 'Date'
	String get media_meta_date => 'Date';

	/// en: 'Size'
	String get media_meta_size => 'Size';

	/// en: 'Blossom servers'
	String get media_servers_section => 'Blossom servers';

	/// en: 'My servers'
	String get media_servers_my_list => 'My servers';

	/// en: 'Main server'
	String get media_servers_main => 'Main server';

	/// en: 'Server URL (https://...)'
	String get media_servers_add_hint => 'Server URL (https://...)';

	/// en: 'Select'
	String get media_servers_select => 'Select';

	/// en: 'No Blossom servers added yet'
	String get media_servers_none => 'No Blossom servers added yet';

	/// en: 'Account'
	String get settings_section_account => 'Account';

	/// en: 'Appearance'
	String get settings_section_appearance => 'Appearance';

	/// en: 'Preferences'
	String get settings_section_preferences => 'Preferences';

	/// en: 'Danger zone'
	String get settings_section_danger => 'Danger zone';

	/// en: 'Public key (npub)'
	String get settings_public_key => 'Public key (npub)';

	/// en: 'Secret key (nsec)'
	String get settings_secret_key => 'Secret key (nsec)';

	/// en: 'Reveal'
	String get settings_secret_key_reveal => 'Reveal';

	/// en: 'Hide'
	String get settings_secret_key_hide => 'Hide';

	/// en: 'Secret key copied'
	String get settings_secret_key_copied => 'Secret key copied';

	/// en: 'Never share your secret key. Anyone with it can take full control of your account.'
	String get settings_secret_key_warning => 'Never share your secret key. Anyone with it can take full control of your account.';

	/// en: 'Public key copied'
	String get settings_public_key_copied => 'Public key copied';

	/// en: 'Using external signer'
	String get settings_using_external_signer => 'Using external signer';

	/// en: 'Theme'
	String get settings_theme_label => 'Theme';

	/// en: 'Graphite'
	String get settings_theme_graphite => 'Graphite';

	/// en: 'Noir'
	String get settings_theme_noir => 'Noir';

	/// en: 'Neige'
	String get settings_theme_neige => 'Neige';

	/// en: 'Ivory'
	String get settings_theme_ivory => 'Ivory';

	/// en: 'Text size'
	String get settings_text_size_label => 'Text size';

	/// en: 'Language'
	String get settings_language_label => 'Language';

	/// en: 'Gossip protocol'
	String get settings_pref_gossip => 'Gossip protocol';

	/// en: 'Connect to relays where your contacts post, for a richer feed.'
	String get settings_pref_gossip_desc => 'Connect to relays where your contacts post, for a richer feed.';

	/// en: 'Link previews'
	String get settings_pref_link_preview => 'Link previews';

	/// en: 'Image previews'
	String get settings_pref_image_preview => 'Image previews';

	/// en: 'Video previews'
	String get settings_pref_video_preview => 'Video previews';

	/// en: 'Keys'
	String get settings_section_keys => 'Keys';

	/// en: '/ month'
	String get settings_plan_period => '/ month';

	/// en: 'Subscription management coming soon.'
	String get settings_subscription_coming_soon => 'Subscription management coming soon.';

	/// en: 'Current plan'
	String get sub_current_plan => 'Current plan';

	/// en: 'Current plan'
	String get sub_current => 'Current plan';

	/// en: 'Trial active — ends {{date}}'
	String sub_trial_active({required Object date}) => 'Trial active — ends ${date}';

	/// en: 'Subscription ending on {{date}} — will revert to Free'
	String sub_ending_on({required Object date}) => 'Subscription ending on ${date} — will revert to Free';

	/// en: 'Next renewal'
	String get sub_next_renewal => 'Next renewal';

	/// en: 'Payment method'
	String get sub_payment_method => 'Payment method';

	/// en: 'Last payment'
	String get sub_last_payment => 'Last payment';

	/// en: 'Upgrade now'
	String get sub_upgrade_now => 'Upgrade now';

	/// en: 'Subscribe'
	String get sub_subscribe => 'Subscribe';

	/// en: 'Manage subscription'
	String get sub_manage => 'Manage subscription';

	/// en: 'Manage subscription'
	String get sub_manage_subscription => 'Manage subscription';

	/// en: 'Manage billing'
	String get sub_manage_billing => 'Manage billing';

	/// en: 'Cancel subscription'
	String get sub_cancel => 'Cancel subscription';

	/// en: 'Cancelling will keep your access until the end of the current billing period.'
	String get sub_cancel_note => 'Cancelling will keep your access until the end of the current billing period.';

	/// en: 'Cancel subscription?'
	String get sub_cancel_title => 'Cancel subscription?';

	/// en: 'Your subscription will end on {{date}}. You'll keep full access until then.'
	String sub_cancel_desc({required Object date}) => 'Your subscription will end on ${date}. You\'ll keep full access until then.';

	/// en: 'Yes, cancel'
	String get sub_cancel_confirm => 'Yes, cancel';

	/// en: 'Subscription will end at the current period.'
	String get sub_cancel_success => 'Subscription will end at the current period.';

	/// en: 'Resume subscription'
	String get sub_resume => 'Resume subscription';

	/// en: 'Your subscription ends on {{date}}. Resume to keep access after that date.'
	String sub_resume_desc({required Object date}) => 'Your subscription ends on ${date}. Resume to keep access after that date.';

	/// en: 'Subscription resumed successfully.'
	String get sub_resume_success => 'Subscription resumed successfully.';

	/// en: 'Keep subscription'
	String get sub_keep => 'Keep subscription';

	/// en: 'Action failed. Please try again.'
	String get sub_action_failed => 'Action failed. Please try again.';

	/// en: 'Pending plan change'
	String get sub_pending_change => 'Pending plan change';

	/// en: 'Change'
	String get sub_change_label => 'Change';

	/// en: 'Takes effect on'
	String get sub_takes_effect => 'Takes effect on';

	/// en: 'Scheduled on'
	String get sub_scheduled_on => 'Scheduled on';

	/// en: 'Cancel this change'
	String get sub_cancel_change => 'Cancel this change';

	/// en: 'Pending plan change cancelled.'
	String get sub_cancel_change_success => 'Pending plan change cancelled.';

	/// en: 'Plan change scheduled for next cycle.'
	String get sub_change_success => 'Plan change scheduled for next cycle.';

	/// en: 'Manage plans'
	String get sub_manage_plans => 'Manage plans';

	/// en: 'Switch'
	String get sub_switch => 'Switch';

	/// en: 'Switch to {{plan}}?'
	String sub_switch_title({required Object plan}) => 'Switch to ${plan}?';

	/// en: 'You'll pay {{price}} from {{date}}. You keep {{current}} until then.'
	String sub_switch_desc({required Object price, required Object date, required Object current}) => 'You\'ll pay ${price} from ${date}. You keep ${current} until then.';

	/// en: 'You'll pay {{price}} from your next renewal. You keep {{current}} until then.'
	String sub_switch_desc_no_date({required Object price, required Object current}) => 'You\'ll pay ${price} from your next renewal. You keep ${current} until then.';

	/// en: 'Yes, switch'
	String get sub_switch_confirm => 'Yes, switch';

	/// en: 'We couldn't load the plans'
	String get pricing_plans_load_error => 'We couldn\'t load the plans';

	/// en: 'Check your connection and try again.'
	String get pricing_plans_load_hint => 'Check your connection and try again.';

	/// en: 'The store will show the price before you pay.'
	String get pricing_store_price_later => 'The store will show the price before you pay.';

	/// en: 'You can upgrade your plan or switch payment methods once your current billing cycle ends.'
	String get sub_note_lightning => 'You can upgrade your plan or switch payment methods once your current billing cycle ends.';

	/// en: 'Changing your payment method requires a cancellation of your current subscription, then simply resubscribe once your current billing cycle ends.'
	String get sub_note_stripe => 'Changing your payment method requires a cancellation of your current subscription, then simply resubscribe once your current billing cycle ends.';

	/// en: 'Payment history'
	String get sub_payment_history => 'Payment history';

	/// en: 'No payments recorded yet'
	String get sub_no_payments => 'No payments recorded yet';

	/// en: 'Failed to load subscription data. Please try again.'
	String get sub_load_error => 'Failed to load subscription data. Please try again.';

	/// en: 'Retry'
	String get sub_retry => 'Retry';

	/// en: 'Billing details'
	String get sub_billing_details => 'Billing details';

	/// en: 'Actions'
	String get sub_actions => 'Actions';

	/// en: 'Plan'
	String get sub_plan_label => 'Plan';

	/// en: 'Status'
	String get sub_status_label => 'Status';

	/// en: 'Active'
	String get sub_status_active => 'Active';

	/// en: 'Trial'
	String get sub_status_trial => 'Trial';

	/// en: 'Cancelling'
	String get sub_status_cancelling => 'Cancelling';

	/// en: 'Inactive'
	String get sub_status_inactive => 'Inactive';

	/// en: 'Subscription & Usage'
	String get subscription => 'Subscription & Usage';

	/// en: 'Subscription'
	String get sub_subscription_tab => 'Subscription';

	/// en: 'Usage'
	String get sub_usage_tab => 'Usage';

	/// en: 'Unlimited'
	String get sub_usage_unlimited => 'Unlimited';

	/// en: 'Locked'
	String get sub_usage_locked => 'Locked';

	/// en: 'Upgrade to unlock this feature'
	String get sub_usage_upgrade_prompt => 'Upgrade to unlock this feature';

	/// en: 'Resets in {{time}}'
	String sub_usage_resets_in({required Object time}) => 'Resets in ${time}';

	/// en: 'Resets soon'
	String get sub_usage_resets_soon => 'Resets soon';

	/// en: 'Could not load usage data'
	String get sub_usage_load_error => 'Could not load usage data';

	/// en: 'Quota exceeded'
	String get usage_quota_exceeded => 'Quota exceeded';

	/// en: 'Quota exceeded — renews in {{time}}'
	String usage_quota_exceeded_renews({required Object time}) => 'Quota exceeded — renews in ${time}';

	/// en: '{{count}} days'
	String usage_renews_days({required Object count}) => '${count} days';

	/// en: '{{count}} hours'
	String usage_renews_hours({required Object count}) => '${count} hours';

	/// en: 'moments'
	String get usage_renews_soon => 'moments';

	/// en: 'Storage full'
	String get usage_limit_reached_short => 'Storage full';

	/// en: 'Upgrade'
	String get usage_upgrade => 'Upgrade';

	/// en: 'Log out'
	String get settings_logout => 'Log out';

	/// en: 'Log out?'
	String get settings_logout_confirm_title => 'Log out?';

	/// en: 'Your keys will be removed from this device.'
	String get settings_logout_confirm_desc => 'Your keys will be removed from this device.';

	/// en: 'Lightning'
	String get settings_payment_method_lightning => 'Lightning';

	/// en: 'Card'
	String get settings_payment_method_card => 'Card';

	/// en: 'Points'
	String get settings_payment_method_points => 'Points';

	/// en: 'No data yet'
	String get analytics_no_data => 'No data yet';

	/// en: 'No data for this period'
	String get analytics_no_data_period => 'No data for this period';

	/// en: 'Top Content'
	String get analytics_top_content => 'Top Content';

	/// en: 'No content yet'
	String get analytics_no_content => 'No content yet';

	/// en: 'Followers'
	String get analytics_stat_followers => 'Followers';

	/// en: 'Following'
	String get analytics_stat_following => 'Following';

	/// en: 'Notes'
	String get analytics_stat_notes => 'Notes';

	/// en: 'Articles'
	String get analytics_stat_articles => 'Articles';

	/// en: 'Reactions'
	String get analytics_stat_reactions => 'Reactions';

	/// en: 'Reposts'
	String get analytics_stat_reposts => 'Reposts';

	/// en: 'Zaps'
	String get analytics_stat_zaps => 'Zaps';

	/// en: 'Sats earned'
	String get analytics_stat_sats_earned => 'Sats earned';

	/// en: 'Sats Earned'
	String get analytics_chart_sats => 'Sats Earned';

	/// en: 'Sats'
	String get analytics_chart_sats_label => 'Sats';

	/// en: 'Syncing'
	String get analytics_syncing => 'Syncing';

	/// en: 'Reload all data'
	String get analytics_reload_all => 'Reload all data';

	/// en: 'Engagement'
	String get analytics_chart_engagement => 'Engagement';

	/// en: 'Reactions'
	String get analytics_chart_engagement_label => 'Reactions';

	/// en: 'Follower Growth'
	String get analytics_chart_followers => 'Follower Growth';

	/// en: 'Followers'
	String get analytics_chart_followers_label => 'Followers';

	/// en: 'Publishing Frequency'
	String get analytics_chart_publishing => 'Publishing Frequency';

	/// en: 'Notes'
	String get analytics_chart_publishing_label => 'Notes';

	/// en: '#'
	String get analytics_col_rank => '#';

	/// en: 'Content'
	String get analytics_col_content => 'Content';

	/// en: 'Kind'
	String get analytics_col_kind => 'Kind';

	/// en: 'Date'
	String get analytics_col_date => 'Date';

	/// en: 'Sats'
	String get analytics_col_sats => 'Sats';

	/// en: 'Reactions'
	String get analytics_col_reactions => 'Reactions';

	/// en: 'Reposts'
	String get analytics_col_reposts => 'Reposts';

	/// en: 'Zaps'
	String get analytics_col_zaps => 'Zaps';

	/// en: 'Note'
	String get analytics_kind_note => 'Note';

	/// en: 'Article'
	String get analytics_kind_article => 'Article';

	/// en: 'Draft'
	String get analytics_kind_draft => 'Draft';

	/// en: '(no content)'
	String get analytics_no_content_text => '(no content)';

	/// en: 'just now'
	String get analytics_time_just_now => 'just now';

	/// en: 'Followers list'
	String get analytics_followers_list_btn => 'Followers list';

	/// en: 'Followers'
	String get analytics_followers_list_title => 'Followers';

	/// en: 'No followers to show yet'
	String get analytics_followers_list_empty => 'No followers to show yet';

	/// en: 'Followers on {{date}}'
	String analytics_followers_on({required Object date}) => 'Followers on ${date}';

	/// en: 'Activity on {{date}}'
	String analytics_content_on({required Object date}) => 'Activity on ${date}';

	/// en: 'Content Drill-Down'
	String get analytics_drilldown_upsell_title => 'Content Drill-Down';

	/// en: 'Click-through bar analysis lets you see exactly which notes and articles drove your stats on any given day. This in-depth view is available on the Premium plan.'
	String get analytics_drilldown_upsell_description => 'Click-through bar analysis lets you see exactly which notes and articles drove your stats on any given day. This in-depth view is available on the Premium plan.';

	/// en: 'Per-day content breakdown'
	String get analytics_drilldown_feature_1 => 'Per-day content breakdown';

	/// en: 'Click any chart bar to inspect posts'
	String get analytics_drilldown_feature_2 => 'Click any chart bar to inspect posts';

	/// en: 'See zaps and reactions per note/article'
	String get analytics_drilldown_feature_3 => 'See zaps and reactions per note/article';

	/// en: 'Identify your best-performing content'
	String get analytics_drilldown_feature_4 => 'Identify your best-performing content';

	/// en: 'Extended Analytics History'
	String get analytics_history_upsell_title => 'Extended Analytics History';

	/// en: 'Viewing analytics beyond 3 months requires the Premium plan. Unlock up to 3 years of historical data to understand long-term trends in your content performance.'
	String get analytics_history_upsell_description => 'Viewing analytics beyond 3 months requires the Premium plan. Unlock up to 3 years of historical data to understand long-term trends in your content performance.';

	/// en: 'Analytics history up to 3 years'
	String get analytics_history_feature_1 => 'Analytics history up to 3 years';

	/// en: 'All time-range filters (6m, 1y, 2y, 3y)'
	String get analytics_history_feature_2 => 'All time-range filters (6m, 1y, 2y, 3y)';

	/// en: 'Long-term follower growth trends'
	String get analytics_history_feature_3 => 'Long-term follower growth trends';

	/// en: 'Historical zaps and engagement data'
	String get analytics_history_feature_4 => 'Historical zaps and engagement data';

	/// en: '$ USD'
	String get pricing_toggle_usd => '\$ USD';

	/// en: '⚡ Sats'
	String get pricing_toggle_sats => '⚡ Sats';

	/// en: 'sats / month'
	String get pricing_sats_period => 'sats / month';

	/// en: '≈ {{price}} / month'
	String pricing_approx_usd({required Object price}) => '≈ ${price} / month';

	/// en: '≈ {{sats}} sats / month'
	String pricing_approx_sats({required Object sats}) => '≈ ${sats} sats / month';

	/// en: '≈ {{sats}} sats / month · 10% off with ⚡'
	String pricing_approx_sats_discount({required Object sats}) => '≈ ${sats} sats / month · 10% off with ⚡';

	/// en: '{{plan}} plan'
	String pricing_plan_label({required Object plan}) => '${plan} plan';

	/// en: 'WELCOME BACK,'
	String get pricing_welcome_back => 'WELCOME BACK,';

	/// en: 'You're one plan away from'
	String get pricing_headline_1 => 'You\'re one plan away from';

	/// en: 'owning your creative future.'
	String get pricing_headline_2 => 'owning your creative future.';

	/// en: 'Your keys, your content, your revenue. Join thousands of creators publishing on Nostr — censorship-resistant, Lightning-native, and fully yours.'
	String get pricing_body => 'Your keys, your content, your revenue. Join thousands of creators publishing on Nostr — censorship-resistant, Lightning-native, and fully yours.';

	/// en: 'No commission on earnings'
	String get pricing_pill_no_commission => 'No commission on earnings';

	/// en: 'Cancel anytime'
	String get pricing_pill_cancel => 'Cancel anytime';

	/// en: 'Pay in sats or fiat'
	String get pricing_pill_pay => 'Pay in sats or fiat';

	/// en: 'Self-sovereign identity'
	String get pricing_pill_sovereign => 'Self-sovereign identity';

	/// en: 'Your trial has ended'
	String get pricing_trial_ended_title => 'Your trial has ended';

	/// en: 'Choose a plan to continue. Your content, keys and subscribers are safe.'
	String get pricing_trial_ended_body => 'Choose a plan to continue. Your content, keys and subscribers are safe.';

	/// en: 'Change user'
	String get pricing_change_user => 'Change user';

	/// en: 'Pay with Bitcoin Lightning and get 10% off any plan.'
	String get pricing_ln_discount_off => 'Pay with Bitcoin Lightning and get 10% off any plan.';

	/// en: 'Sats prices already include a 10% Lightning discount.'
	String get pricing_ln_discount_on => 'Sats prices already include a 10% Lightning discount.';

	/// en: 'Most popular'
	String get pricing_most_popular => 'Most popular';

	/// en: 'Subscribe'
	String get pricing_cta_subscribe => 'Subscribe';

	/// en: 'Cancel anytime. Billed monthly.'
	String get pricing_footer => 'Cancel anytime. Billed monthly.';

	/// en: 'Legal'
	String get legal => 'Legal';

	/// en: 'Terms of Use'
	String get termsOfUse => 'Terms of Use';

	/// en: 'Privacy Policy'
	String get privacyPolicy => 'Privacy Policy';

	/// en: 'About'
	String get settings_section_about => 'About';

	/// en: 'What's New'
	String get whatsNew => 'What\'s New';

	/// en: 'Everything new in Yaki Pro, newest first.'
	String get whatsNew_intro => 'Everything new in Yaki Pro, newest first.';

	/// en: 'Pay with Lightning'
	String get pricing_pay_lightning => 'Pay with Lightning';

	/// en: 'Waiting for payment…'
	String get pricing_waiting => 'Waiting for payment…';

	/// en: 'Cancel'
	String get pricing_cancel => 'Cancel';

	/// en: 'Lightning Invoice'
	String get invoice_label => 'Lightning Invoice';

	/// en: 'Invalid invoice'
	String get invoice_invalid => 'Invalid invoice';

	/// en: 'Invoice copied'
	String get invoice_copied => 'Invoice copied';

	/// en: 'Invoice copied!'
	String get pricing_invoice_copied => 'Invoice copied!';

	/// en: 'Payment confirmed!'
	String get pricing_payment_confirmed => 'Payment confirmed!';

	/// en: '{{plan}} plan activated'
	String pricing_plan_activated({required Object plan}) => '${plan} plan activated';

	/// en: '· renews {{date}}'
	String pricing_renews({required Object date}) => '· renews ${date}';

	/// en: 'Refreshing your session…'
	String get pricing_refreshing => 'Refreshing your session…';

	/// en: 'The account changed. Close this invoice and start again with the intended account.'
	String get pricing_invoice_session_expired => 'The account changed. Close this invoice and start again with the intended account.';

	/// en: 'A payment update was received for this account. Check your subscription status; this does not confirm this invoice.'
	String get pricing_invoice_update => 'A payment update was received for this account. Check your subscription status; this does not confirm this invoice.';

	/// en: 'Connection lost. Please refresh if payment was sent.'
	String get pricing_connection_lost => 'Connection lost. Please refresh if payment was sent.';

	/// en: 'Restore purchases'
	String get pricing_restore_purchases => 'Restore purchases';

	/// en: 'Nothing to restore'
	String get pricing_restore_nothing => 'Nothing to restore';

	/// en: 'This purchase is already linked to another account. Sign in with that account to use it.'
	String get pricing_restore_other_account => 'This purchase is already linked to another account. Sign in with that account to use it.';

	/// en: 'Your subscription is already active.'
	String get pricing_restore_already_active => 'Your subscription is already active.';

	/// en: 'You already have an active subscription on this plan.'
	String get pricing_error_iap_already_active => 'You already have an active subscription on this plan.';

	/// en: 'Your subscription was purchased in another app. Change or cancel it there first.'
	String get pricing_error_iap_manage_in_other_app => 'Your subscription was purchased in another app. Change or cancel it there first.';

	/// en: 'Manage subscription'
	String get pricing_manage_on_store => 'Manage subscription';

	/// en: 'File export is not available on desktop yet.'
	String get desktop_file_export_unavailable => 'File export is not available on desktop yet.';

	/// en: 'Media and attachments are not available on desktop yet.'
	String get desktop_media_files_unavailable => 'Media and attachments are not available on desktop yet.';

	/// en: 'Purchases and Stripe payout setup are unavailable on desktop.'
	String get desktop_payments_unavailable => 'Purchases and Stripe payout setup are unavailable on desktop.';

	/// en: 'You have an active subscription managed at yakihonne.pro. Visit there to change or cancel your plan.'
	String get pricing_web_managed => 'You have an active subscription managed at yakihonne.pro. Visit there to change or cancel your plan.';

	/// en: 'Your subscription is active.'
	String get sub_managed_via_web => 'Your subscription is active.';

	/// en: 'Failed to get checkout link. Please try again.'
	String get pricing_error_checkout => 'Failed to get checkout link. Please try again.';

	/// en: 'We couldn't confirm your purchase. If you were charged, use Restore purchases or contact support.'
	String get pricing_error_validation => 'We couldn\'t confirm your purchase. If you were charged, use Restore purchases or contact support.';

	/// en: 'Confirming your new plan with the store. This can take a moment — no need to buy again.'
	String get pricing_iap_switching_plan => 'Confirming your new plan with the store. This can take a moment — no need to buy again.';

	/// en: 'We can't reach our server, so we can't start your plan right now. You have not been charged. Please try again later.'
	String get pricing_error_server_down => 'We can\'t reach our server, so we can\'t start your plan right now. You have not been charged. Please try again later.';

	/// en: 'The store couldn't complete the purchase. You have not been charged.'
	String get pricing_error_store => 'The store couldn\'t complete the purchase. You have not been charged.';

	/// en: 'This plan isn't available from the store right now. Please try again later.'
	String get pricing_error_product_unavailable => 'This plan isn\'t available from the store right now. Please try again later.';

	/// en: 'Couldn't restore purchases. Please check your connection and try again.'
	String get pricing_error_restore_failed => 'Couldn\'t restore purchases. Please check your connection and try again.';

	/// en: 'You already have an active web subscription. Manage or cancel it from Settings before subscribing here to avoid being charged twice.'
	String get pricing_error_stripe_active => 'You already have an active web subscription. Manage or cancel it from Settings before subscribing here to avoid being charged twice.';

	/// en: 'You already have an active subscription. Manage or cancel it from Settings before paying here to avoid being charged twice.'
	String get pricing_error_other_active => 'You already have an active subscription. Manage or cancel it from Settings before paying here to avoid being charged twice.';

	/// en: 'Lightning payments are not configured.'
	String get pricing_error_ln_not_configured => 'Lightning payments are not configured.';

	/// en: 'Failed to fetch Lightning address.'
	String get pricing_error_ln_fetch => 'Failed to fetch Lightning address.';

	/// en: 'Invalid Lightning address response.'
	String get pricing_error_ln_invalid => 'Invalid Lightning address response.';

	/// en: 'Failed to generate Lightning invoice.'
	String get pricing_error_ln_invoice => 'Failed to generate Lightning invoice.';

	/// en: 'Checkout'
	String get checkout_title => 'Checkout';

	/// en: 'Completing your purchase…'
	String get checkout_processing => 'Completing your purchase…';

	/// en: 'Keep this screen open — this usually takes a few seconds.'
	String get checkout_processing_hint => 'Keep this screen open — this usually takes a few seconds.';

	/// en: 'Order summary'
	String get checkout_order_summary => 'Order summary';

	/// en: 'Plan'
	String get checkout_plan => 'Plan';

	/// en: 'Total'
	String get checkout_total => 'Total';

	/// en: 'Payment method'
	String get checkout_method => 'Payment method';

	/// en: 'In-app purchase'
	String get checkout_method_iap => 'In-app purchase';

	/// en: 'Card'
	String get checkout_method_stripe => 'Card';

	/// en: 'Bitcoin Lightning'
	String get checkout_method_ln => 'Bitcoin Lightning';

	/// en: 'Payment couldn't be completed'
	String get checkout_failed => 'Payment couldn\'t be completed';

	/// en: 'Try again'
	String get checkout_retry => 'Try again';

	/// en: 'Payment not confirmed yet'
	String get checkout_wait_title => 'Payment not confirmed yet';

	/// en: 'The store hasn't confirmed this payment yet. If you paid, your plan starts as soon as the confirmation arrives. You can close this screen.'
	String get checkout_wait_store => 'The store hasn\'t confirmed this payment yet. If you paid, your plan starts as soon as the confirmation arrives. You can close this screen.';

	/// en: 'Your payment is pending. Your plan starts once the store confirms it, so there is no need to buy again. You can close this screen.'
	String get checkout_wait_pending => 'Your payment is pending. Your plan starts once the store confirms it, so there is no need to buy again. You can close this screen.';

	/// en: 'The store has your payment, but we couldn't confirm your plan yet. We keep checking, so please don't buy again. You can close this screen.'
	String get checkout_wait_server => 'The store has your payment, but we couldn\'t confirm your plan yet. We keep checking, so please don\'t buy again. You can close this screen.';

	/// en: 'Check again'
	String get checkout_check_again => 'Check again';

	/// en: 'We couldn't check your purchases, so we don't know yet if there is something to restore. Check your connection and try again.'
	String get pricing_restore_check_failed => 'We couldn\'t check your purchases, so we don\'t know yet if there is something to restore. Check your connection and try again.';

	/// en: 'Your payment is still pending. Your plan starts once the store confirms it.'
	String get pricing_restore_pending => 'Your payment is still pending. Your plan starts once the store confirms it.';

	/// en: 'We opened checkout in your browser. Come back once you're done — your plan activates automatically.'
	String get checkout_stripe_opened => 'We opened checkout in your browser. Come back once you\'re done — your plan activates automatically.';

	/// en: 'Set up your identity'
	String get checkout_setup_identity => 'Set up your identity';

	/// en: 'Skip for now'
	String get checkout_skip => 'Skip for now';

	/// en: 'Choose your name'
	String get onboarding_title => 'Choose your name';

	/// en: 'Welcome aboard'
	String get onboarding_eyebrow => 'Welcome aboard';

	/// en: 'Claim your name'
	String get onboarding_heading => 'Claim your name';

	/// en: 'Pick one name and we'll set up your profile link, your NIP-05 address and your Lightning address at once.'
	String get onboarding_desc => 'Pick one name and we\'ll set up your profile link, your NIP-05 address and your Lightning address at once.';

	/// en: 'Username'
	String get onboarding_name_label => 'Username';

	/// en: 'yourname'
	String get onboarding_name_hint => 'yourname';

	/// en: 'NIP-05 address'
	String get onboarding_nostr_address => 'NIP-05 address';

	/// en: 'Lightning address'
	String get onboarding_lightning_address => 'Lightning address';

	/// en: 'Optional — leave empty to skip creating a wallet.'
	String get onboarding_lightning_desc => 'Optional — leave empty to skip creating a wallet.';

	/// en: 'Usernames are lowercase, 3–30 characters, letters, numbers, _ and - only. They cannot be changed once set.'
	String get onboarding_username_rules => 'Usernames are lowercase, 3–30 characters, letters, numbers, _ and - only. They cannot be changed once set.';

	/// en: 'Use 3–30 lowercase letters, numbers, _ or - only.'
	String get onboarding_username_invalid => 'Use 3–30 lowercase letters, numbers, _ or - only.';

	/// en: 'Claim my name'
	String get onboarding_claim => 'Claim my name';

	/// en: 'You're all set'
	String get onboarding_done_title => 'You\'re all set';

	/// en: 'Your identity is ready across Yakihonne.'
	String get onboarding_done_desc => 'Your identity is ready across Yakihonne.';

	/// en: 'Continue'
	String get onboarding_done_cta => 'Continue';

	/// en: 'Wallet connection'
	String get onboarding_wallet_backup => 'Wallet connection';

	/// en: 'Back up this connection string to use your wallet elsewhere. Anyone who has it can spend your funds.'
	String get onboarding_wallet_backup_desc => 'Back up this connection string to use your wallet elsewhere. Anyone who has it can spend your funds.';

	/// en: 'Could not save the file'
	String get onboarding_wallet_backup_failed => 'Could not save the file';

	/// en: 'Maybe later'
	String get onboarding_maybe_later => 'Maybe later';

	/// en: 'Replace the NIP-05 address on my Nostr profile'
	String get onboarding_override_nip05 => 'Replace the NIP-05 address on my Nostr profile';

	/// en: 'Replace the Lightning address on my Nostr profile'
	String get onboarding_override_lud16 => 'Replace the Lightning address on my Nostr profile';

	/// en: 'Replace the NIP-05 and Lightning addresses on my Nostr profile'
	String get onboarding_override_both => 'Replace the NIP-05 and Lightning addresses on my Nostr profile';

	/// en: 'Your profile currently uses {{current}}. Unchecking keeps your profile as it is — the name is still claimed on your account.'
	String onboarding_override_desc({required Object current}) => 'Your profile currently uses ${current}. Unchecking keeps your profile as it is — the name is still claimed on your account.';

	/// en: 'That name is already taken for a wallet. Try another one.'
	String get onboarding_wallet_taken => 'That name is already taken for a wallet. Try another one.';

	/// en: 'That didn't go through. Try again.'
	String get onboarding_claim_failed => 'That didn\'t go through. Try again.';

	/// en: 'The wallet may already have been created, so it can't be tried again here. Clear the Lightning address to continue without it.'
	String get onboarding_wallet_uncertain => 'The wallet may already have been created, so it can\'t be tried again here. Clear the Lightning address to continue without it.';

	/// en: 'The wallet was set up but the response couldn't be read. Try again.'
	String get onboarding_wallet_unreadable => 'The wallet was set up but the response couldn\'t be read. Try again.';

	/// en: 'Validate'
	String get onboarding_validate => 'Validate';

	/// en: 'Available'
	String get onboarding_status_available => 'Available';

	/// en: 'Taken'
	String get onboarding_status_taken => 'Taken';

	/// en: 'Already yours'
	String get onboarding_status_already_set => 'Already yours';

	/// en: 'Start'
	String get onboarding_start => 'Start';

	/// en: 'Creator'
	String get pricing_plan_creator_name => 'Creator';

	/// en: '\$11.99'
	String get pricing_plan_creator_price => '\$11.99';

	/// en: '18,000'
	String get pricing_plan_creator_sats => '18,000';

	/// en: 'Get Creator'
	String get pricing_plan_creator_cta => 'Get Creator';

	/// en: 'For writers who want to publish, monetize, and understand their audience.'
	String get pricing_plan_creator_desc => 'For writers who want to publish, monetize, and understand their audience.';

	/// en: 'Premium'
	String get pricing_plan_pro_name => 'Premium';

	/// en: '\$22.99'
	String get pricing_plan_pro_price => '\$22.99';

	/// en: '38,000'
	String get pricing_plan_pro_sats => '38,000';

	/// en: 'Get Premium'
	String get pricing_plan_pro_cta => 'Get Premium';

	/// en: 'Current Plan'
	String get pricing_current_plan => 'Current Plan';

	/// en: 'Upgrade to Premium'
	String get pricing_upgrade_to_premium => 'Upgrade to Premium';

	/// en: 'For serious creators who want AI in their corner and the full analytics picture.'
	String get pricing_plan_pro_desc => 'For serious creators who want AI in their corner and the full analytics picture.';

	/// en: 'Unlimited articles & notes publishing'
	String get pricing_feature_unlimited_publishing => 'Unlimited articles & notes publishing';

	/// en: 'Nostr-native identity (npub / nsec)'
	String get pricing_feature_nostr_identity => 'Nostr-native identity (npub / nsec)';

	/// en: 'Premium content gating (NIP-63)'
	String get pricing_feature_content_gating => 'Premium content gating (NIP-63)';

	/// en: 'Subscriber management'
	String get pricing_feature_subscriber_mgmt => 'Subscriber management';

	/// en: 'Lightning paywall — no commission'
	String get pricing_feature_ln_paywall => 'Lightning paywall — no commission';

	/// en: 'Creator Analytics — up to 3 months'
	String get pricing_feature_analytics_3m => 'Creator Analytics — up to 3 months';

	/// en: '50 GB Blossom media storage'
	String get pricing_feature_storage_50 => '50 GB Blossom media storage';

	/// en: 'AI Writing Assistant'
	String get pricing_feature_ai_writing => 'AI Writing Assistant';

	/// en: 'Second Reader AI (5 personas)'
	String get pricing_feature_second_reader => 'Second Reader AI (5 personas)';

	/// en: 'Energy Mapper'
	String get pricing_feature_energy_mapper => 'Energy Mapper';

	/// en: 'Everything in Creator'
	String get pricing_feature_everything_creator => 'Everything in Creator';

	/// en: 'AI Writing Assistant — unlimited'
	String get pricing_feature_ai_writing_unlimited => 'AI Writing Assistant — unlimited';

	/// en: 'Second Reader AI (all 5 personas)'
	String get pricing_feature_second_reader_all => 'Second Reader AI (all 5 personas)';

	/// en: 'Energy Mapper — per-sentence emotion graph'
	String get pricing_feature_energy_mapper_full => 'Energy Mapper — per-sentence emotion graph';

	/// en: 'Inline diff viewer — accept / reject changes'
	String get pricing_feature_diff_viewer => 'Inline diff viewer — accept / reject changes';

	/// en: 'Analytics — up to 3 years of history'
	String get pricing_feature_analytics_3y => 'Analytics — up to 3 years of history';

	/// en: 'Click-through bar drill-down per note/article'
	String get pricing_feature_bar_drilldown => 'Click-through bar drill-down per note/article';

	/// en: '100 GB Blossom media storage'
	String get pricing_feature_storage_100 => '100 GB Blossom media storage';

	/// en: 'Early access to new features'
	String get pricing_feature_early_access => 'Early access to new features';

	/// en: 'Write something...'
	String get note_desktop_write_something => 'Write something...';

	/// en: 'Paid note'
	String get note_desktop_paid_note => 'Paid note';

	/// en: 'What's on your mind?'
	String get note_editor_placeholder => 'What\'s on your mind?';

	/// en: 'Publish'
	String get note_editor_publish => 'Publish';

	/// en: 'Preview'
	String get note_editor_preview => 'Preview';

	/// en: 'Write'
	String get note_editor_write => 'Write';

	/// en: '{{count}} characters'
	String note_editor_characters({required Object count}) => '${count} characters';

	/// en: 'Note published'
	String get note_editor_publish_success => 'Note published';

	/// en: 'Note scheduled'
	String get note_editor_schedule_success => 'Note scheduled';

	/// en: 'Failed to publish note'
	String get note_editor_publish_error => 'Failed to publish note';

	/// en: 'Write something first'
	String get note_editor_empty_error => 'Write something first';

	/// en: 'Draft restored'
	String get note_editor_draft_restored => 'Draft restored';

	/// en: 'GIF'
	String get note_editor_gif => 'GIF';

	/// en: 'Emoji'
	String get note_editor_emoji => 'Emoji';

	/// en: 'Media'
	String get note_editor_media => 'Media';

	/// en: 'Schedule'
	String get note_editor_schedule => 'Schedule';

	/// en: 'No relays configured. Set your outbox relays first.'
	String get note_editor_no_relays => 'No relays configured. Set your outbox relays first.';

	/// en: 'None of your relays support premium content (NIP-63). Set up a relay in the Subscribers view first.'
	String get note_editor_no_premium_relays => 'None of your relays support premium content (NIP-63). Set up a relay in the Subscribers view first.';

	/// en: 'Error generating event'
	String get note_editor_error_generating => 'Error generating event';

	/// en: 'Failed to send note'
	String get note_editor_error_sending => 'Failed to send note';

	/// en: 'Premium isn't ready yet'
	String get premium_gate_setup_title => 'Premium isn\'t ready yet';

	/// en: 'Finish the setup below before publishing premium content.'
	String get premium_gate_setup_desc => 'Finish the setup below before publishing premium content.';

	/// en: 'No subscription plan'
	String get premium_gate_gap_plans_title => 'No subscription plan';

	/// en: 'Enable a payment provider and add at least one pricing tier so subscribers have something to buy.'
	String get premium_gate_gap_plans_desc => 'Enable a payment provider and add at least one pricing tier so subscribers have something to buy.';

	/// en: 'No premium relay'
	String get premium_gate_gap_relays_title => 'No premium relay';

	/// en: 'Your relay list has no NIP-63 relay, so premium content has nowhere to be published.'
	String get premium_gate_gap_relays_desc => 'Your relay list has no NIP-63 relay, so premium content has nowhere to be published.';

	/// en: 'Set up plans'
	String get premium_gate_setup_action => 'Set up plans';

	/// en: 'Premium content'
	String get note_editor_premium_content => 'Premium content';

	/// en: 'Energy mapper'
	String get note_editor_energy_mapper => 'Energy mapper';

	/// en: 'Give me a catchy title'
	String get article_editor_title_placeholder => 'Give me a catchy title';

	/// en: 'What's on your mind?'
	String get article_editor_body_placeholder => 'What\'s on your mind?';

	/// en: 'Next'
	String get article_editor_next => 'Next';

	/// en: 'Save draft'
	String get article_editor_save_draft => 'Save draft';

	/// en: 'Delete draft'
	String get article_editor_delete_draft => 'Delete draft';

	/// en: 'Draft saved'
	String get article_editor_draft_saved => 'Draft saved';

	/// en: 'Draft deleted'
	String get article_editor_draft_deleted => 'Draft deleted';

	/// en: 'Draft restored — you can keep writing'
	String get article_editor_draft_restored => 'Draft restored — you can keep writing';

	/// en: 'Article published'
	String get article_editor_publish_success => 'Article published';

	/// en: 'Draft saved to relays'
	String get article_editor_draft_success => 'Draft saved to relays';

	/// en: 'Failed to publish article'
	String get article_editor_publish_error => 'Failed to publish article';

	/// en: 'Title is required'
	String get article_editor_empty_title => 'Title is required';

	/// en: 'Content is required'
	String get article_editor_empty_content => 'Content is required';

	/// en: 'New article'
	String get article_editor_new => 'New article';

	/// en: 'Create'
	String get write_picker_title => 'Create';

	/// en: 'Note'
	String get write_picker_note_title => 'Note';

	/// en: 'Short-form text'
	String get write_picker_note_subtitle => 'Short-form text';

	/// en: 'Article'
	String get write_picker_article_title => 'Article';

	/// en: 'Long-form content with rich formatting'
	String get write_picker_article_subtitle => 'Long-form content with rich formatting';

	/// en: 'Edit article'
	String get article_editor_edit => 'Edit article';

	/// en: 'Add cover image'
	String get article_editor_add_cover => 'Add cover image';

	/// en: 'Title and content are required'
	String get article_editor_empty_error => 'Title and content are required';

	/// en: 'Error generating event'
	String get article_editor_error_generating => 'Error generating event';

	/// en: 'We couldn't confirm it was sent. Your text is saved. Check before trying again.'
	String get send_unconfirmed => 'We couldn\'t confirm it was sent. Your text is saved. Check before trying again.';

	/// en: 'No internet connection. Your text is saved. Check before trying again.'
	String get send_offline => 'No internet connection. Your text is saved. Check before trying again.';

	/// en: 'Article published'
	String get article_editor_published => 'Article published';

	/// en: 'Math equation'
	String get article_editor_math => 'Math equation';

	/// en: 'Preview'
	String get article_editor_math_preview => 'Preview';

	/// en: 'Invalid equation'
	String get article_editor_math_invalid => 'Invalid equation';

	/// en: 'Add'
	String get article_editor_math_add => 'Add';

	/// en: 'Save'
	String get article_editor_math_save => 'Save';

	/// en: 'Tag user'
	String get article_editor_tag_user => 'Tag user';

	/// en: 'Search users…'
	String get article_editor_tag_user_search => 'Search users…';

	/// en: 'Table'
	String get article_editor_table => 'Table';

	/// en: 'Title'
	String get article_editor_table_header => 'Title';

	/// en: 'Rows'
	String get article_editor_table_rows => 'Rows';

	/// en: 'Columns'
	String get article_editor_table_columns => 'Columns';

	/// en: 'Add'
	String get article_editor_table_add => 'Add';

	/// en: 'Save'
	String get article_editor_table_save => 'Save';

	/// en: 'Delete'
	String get article_editor_table_delete => 'Delete';

	/// en: 'Separator'
	String get article_editor_separator => 'Separator';

	/// en: 'Image'
	String get article_editor_image => 'Image';

	/// en: 'Export as PDF'
	String get article_editor_export_pdf => 'Export as PDF';

	/// en: 'Failed to export PDF'
	String get article_editor_export_error => 'Failed to export PDF';

	/// en: 'Publish article'
	String get publish_modal_title => 'Publish article';

	/// en: 'Cover image'
	String get publish_modal_cover => 'Cover image';

	/// en: 'Upload cover'
	String get publish_modal_cover_upload => 'Upload cover';

	/// en: 'Change'
	String get publish_modal_cover_change => 'Change';

	/// en: 'Remove'
	String get publish_modal_cover_remove => 'Remove';

	/// en: 'Summary'
	String get publish_modal_summary => 'Summary';

	/// en: 'Short description of your article…'
	String get publish_modal_summary_placeholder => 'Short description of your article…';

	/// en: 'Tags'
	String get publish_modal_tags => 'Tags';

	/// en: 'Add a tag…'
	String get publish_modal_tags_placeholder => 'Add a tag…';

	/// en: 'Add'
	String get publish_modal_tag_add => 'Add';

	/// en: 'Content warning'
	String get publish_modal_sensitive => 'Content warning';

	/// en: 'Mark this article as sensitive content'
	String get publish_modal_sensitive_desc => 'Mark this article as sensitive content';

	/// en: 'Zap splits'
	String get publish_modal_zap_splits => 'Zap splits';

	/// en: 'Split incoming zaps with collaborators'
	String get publish_modal_zap_splits_desc => 'Split incoming zaps with collaborators';

	/// en: 'Add collaborator'
	String get publish_modal_zap_add => 'Add collaborator';

	/// en: 'Remove'
	String get publish_modal_zap_remove => 'Remove';

	/// en: 'Publish'
	String get publish_modal_publish => 'Publish';

	/// en: 'Save as draft'
	String get publish_modal_save_draft => 'Save as draft';

	/// en: '{{count}} words'
	String publish_modal_word_count({required Object count}) => '${count} words';

	/// en: '{{minutes}} min read'
	String publish_modal_read_time({required Object minutes}) => '${minutes} min read';

	/// en: 'Delete old draft after publishing'
	String get publish_modal_delete_old_draft => 'Delete old draft after publishing';

	/// en: 'Energy Map'
	String get energy_mapper_title => 'Energy Map';

	/// en: 'Energy Mapper'
	String get energy_mapper_analyze => 'Energy Mapper';

	/// en: 'Analyzing energy…'
	String get energy_mapper_loading => 'Analyzing energy…';

	/// en: 'Failed to analyze note'
	String get energy_mapper_error => 'Failed to analyze note';

	/// en: 'Write a note first to analyze its energy'
	String get energy_mapper_empty => 'Write a note first to analyze its energy';

	/// en: 'S{{index}}'
	String energy_mapper_sentence({required Object index}) => 'S${index}';

	/// en: 'Energy'
	String get energy_mapper_energy_label => 'Energy';

	/// en: 'Why'
	String get energy_mapper_reason => 'Why';

	/// en: 'Close'
	String get energy_mapper_close => 'Close';

	/// en: 'Tap a chip or dot to inspect a sentence'
	String get energy_mapper_tap_hint => 'Tap a chip or dot to inspect a sentence';

	/// en: 'Low energy'
	String get energy_mapper_label_low => 'Low energy';

	/// en: 'Medium energy'
	String get energy_mapper_label_medium => 'Medium energy';

	/// en: 'High energy'
	String get energy_mapper_label_high => 'High energy';

	/// en: 'Energy Mapper is a Premium feature'
	String get energy_mapper_premium_required => 'Energy Mapper is a Premium feature';

	/// en: 'Premium Plan'
	String get energy_upsell_badge => 'Premium Plan';

	/// en: 'AI Writing Tools'
	String get energy_upsell_title => 'AI Writing Tools';

	/// en: 'The AI Writing Assistant, Second Reader personas, and Energy Mapper are exclusive to the Premium plan. Get AI-powered feedback, per-paragraph analysis, and emotional pacing insights.'
	String get energy_upsell_description => 'The AI Writing Assistant, Second Reader personas, and Energy Mapper are exclusive to the Premium plan. Get AI-powered feedback, per-paragraph analysis, and emotional pacing insights.';

	/// en: 'Upgrade to Premium'
	String get energy_upsell_upgrade => 'Upgrade to Premium';

	/// en: 'Maybe later'
	String get energy_upsell_maybe_later => 'Maybe later';

	/// en: 'Second Reader'
	String get second_reader_title => 'Second Reader';

	/// en: 'Choose your Second Reader'
	String get second_reader_choose => 'Choose your Second Reader';

	/// en: 'Reading your article…'
	String get second_reader_loading => 'Reading your article…';

	/// en: 'Analyzing paragraph…'
	String get second_reader_analyzing => 'Analyzing paragraph…';

	/// en: 'Your reader has no notes yet. Keep writing.'
	String get second_reader_no_reactions => 'Your reader has no notes yet. Keep writing.';

	/// en: 'Fix with AI'
	String get second_reader_fix_with_ai => 'Fix with AI';

	/// en: 'Improve with AI'
	String get second_reader_improve_with_ai => 'Improve with AI';

	/// en: 'Ignore'
	String get second_reader_ignore => 'Ignore';

	/// en: 'Clear'
	String get second_reader_clear => 'Clear';

	/// en: 'Switch'
	String get second_reader_switch => 'Switch';

	/// en: '{{count}} resolved'
	String second_reader_resolved({required Object count}) => '${count} resolved';

	/// en: 'Write at least 50 words before analyzing'
	String get second_reader_min_words => 'Write at least 50 words before analyzing';

	/// en: 'Failed to analyze article'
	String get second_reader_error => 'Failed to analyze article';

	/// en: 'Second Reader is a Premium feature'
	String get second_reader_premium_required => 'Second Reader is a Premium feature';

	/// en: '¶{{index}}'
	String second_reader_paragraph({required Object index}) => '¶${index}';

	/// en: 'Last used'
	String get second_reader_last_used => 'Last used';

	/// en: 'Fixed with AI'
	String get second_reader_fixed_with_ai => 'Fixed with AI';

	/// en: 'Marked as read'
	String get second_reader_marked_read => 'Marked as read';

	/// en: 'Ask YakiAI'
	String get ask_ai_title => 'Ask YakiAI';

	/// en: 'Ask anything…'
	String get ask_ai_placeholder => 'Ask anything…';

	/// en: 'Send'
	String get ask_ai_send => 'Send';

	/// en: 'Clear'
	String get ask_ai_clear => 'Clear';

	/// en: 'Ask me to improve your article, rewrite a section, add an introduction, adjust tone, or anything else.'
	String get ask_ai_empty_hint => 'Ask me to improve your article, rewrite a section, add an introduction, adjust tone, or anything else.';

	/// en: 'The article changed since this suggestion was requested. Ask AI again to review the latest version.'
	String get ask_ai_stale_editor => 'The article changed since this suggestion was requested. Ask AI again to review the latest version.';

	/// en: 'Failed to get AI response'
	String get ask_ai_error => 'Failed to get AI response';

	/// en: 'Thinking…'
	String get ask_ai_loading => 'Thinking…';

	/// en: 'Ask AI is a Premium feature'
	String get ask_ai_premium_required => 'Ask AI is a Premium feature';

	/// en: 'Fix paragraph {{index}}: {{comment}}'
	String ask_ai_prefill_fix({required Object index, required Object comment}) => 'Fix paragraph ${index}: ${comment}';

	/// en: 'Review changes ({{count}})'
	String ask_ai_review_changes({required Object count}) => 'Review changes (${count})';

	/// en: 'Apply'
	String get ask_ai_apply => 'Apply';

	/// en: 'Changes applied'
	String get ask_ai_changes_applied => 'Changes applied';

	/// en: 'Back'
	String get ask_ai_back => 'Back';

	/// en: 'AI Suggestions'
	String get diff_viewer_title => 'AI Suggestions';

	/// en: 'Accept all'
	String get diff_viewer_accept_all => 'Accept all';

	/// en: 'Reject all'
	String get diff_viewer_reject_all => 'Reject all';

	/// en: 'Accept'
	String get diff_viewer_accept => 'Accept';

	/// en: 'Reject'
	String get diff_viewer_reject => 'Reject';

	/// en: 'Accepted'
	String get diff_viewer_accepted => 'Accepted';

	/// en: 'Rejected'
	String get diff_viewer_rejected => 'Rejected';

	/// en: 'Applying changes…'
	String get diff_viewer_applying => 'Applying changes…';

	/// en: 'GIFs'
	String get giphy_gifs => 'GIFs';

	/// en: 'Stickers'
	String get giphy_stickers => 'Stickers';

	/// en: 'Search…'
	String get giphy_search_placeholder => 'Search…';

	/// en: 'No results'
	String get giphy_empty => 'No results';

	/// en: 'Failed to load GIFs'
	String get giphy_loading_error => 'Failed to load GIFs';

	/// en: 'No title'
	String get no_title => 'No title';

	/// en: 'No description'
	String get no_description => 'No description';

	/// en: '{{time}}m read'
	String read_time({required Object time}) => '${time}m read';

	/// en: '{{number}} article(s)'
	String articles_num({required Object number}) => '${number} article(s)';

	/// en: '{{number}} video(s)'
	String videos_num({required Object number}) => '${number} video(s)';

	/// en: 'watch now'
	String get watch_now => 'watch now';

	/// en: 'Public key was copied! 👏'
	String get public_key_copied => 'Public key was copied! 👏';

	/// en: 'Curation'
	String get curation => 'Curation';

	/// en: '{{number}} item(s)'
	String curation_items_num({required Object number}) => '${number} item(s)';

	/// en: 'Posted from'
	String get posted_from => 'Posted from';

	/// en: 'Posted by'
	String get posted_by => 'Posted by';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Edit profile'
	String get editProfile => 'Edit profile';

	/// en: 'Update profile'
	String get updateProfile => 'Update profile';

	/// en: 'Username'
	String get userName => 'Username';

	/// en: 'Your name'
	String get yourName => 'Your name';

	/// en: 'Display name'
	String get displayName => 'Display name';

	/// en: 'Your display name'
	String get yourDisplayName => 'Your display name';

	/// en: 'About you'
	String get aboutYou => 'About you';

	/// en: 'Write something about you'
	String get writeSomethingAboutYou => 'Write something about you';

	/// en: 'Website'
	String get website => 'Website';

	/// en: 'Your website'
	String get yourWebsite => 'Your website';

	/// en: 'NIP-05'
	String get verifyNip05 => 'NIP-05';

	/// en: 'Enter your NIP-05'
	String get enterNip05 => 'Enter your NIP-05';

	/// en: 'Lightning address'
	String get lightningAddress => 'Lightning address';

	/// en: 'Enter your lightning address'
	String get enterLn => 'Enter your lightning address';

	/// en: 'Picture url'
	String get pictureUrl => 'Picture url';

	/// en: 'Enter picture url'
	String get enterPictureUrl => 'Enter picture url';

	/// en: 'Cover url'
	String get coverUrl => 'Cover url';

	/// en: 'Enter cover url'
	String get enterCoverUrl => 'Enter cover url';

	/// en: 'More'
	String get more => 'More';

	/// en: 'Less'
	String get less => 'Less';

	/// en: 'Active'
	String get active => 'Active';

	/// en: 'Add cover'
	String get addCover => 'Add cover';

	/// en: 'Edit cover'
	String get editCover => 'Edit cover';

	/// en: 'Add picture'
	String get addPicture => 'Add picture';

	/// en: 'Edit picture'
	String get editPicture => 'Edit picture';

	/// en: 'Delete cover picture'
	String get deleteCoverPic => 'Delete cover picture';

	/// en: 'Are you sure you want to delete your cover picture?'
	String get deleteCoverPicDesc => 'Are you sure you want to delete your cover picture?';

	/// en: 'Updated successfully'
	String get updatedSuccesfuly => 'Updated successfully';

	/// en: 'Error updating data'
	String get errorUpdatingData => 'Error updating data';

	/// en: 'Submit a valid lightning address'
	String get submitValidLud => 'Submit a valid lightning address';

	/// en: 'Text was copied successfully'
	String get textSuccesfulyCopied => 'Text was copied successfully';

	/// en: 'Yaki username'
	String get yakiUsername => 'Yaki username';

	/// en: 'Yaki NIP-05'
	String get yakiNip05 => 'Yaki NIP-05';

	/// en: 'This address is already set on your Nostr profile.'
	String get yakiNip05AlreadySet => 'This address is already set on your Nostr profile.';

	/// en: 'Change name'
	String get yakiNip05ChangeName => 'Change name';

	/// en: 'Claiming a new name replaces the one you own.'
	String get yakiNip05ReplaceWarning => 'Claiming a new name replaces the one you own.';

	/// en: 'Claim & use'
	String get yakiNip05ClaimAndUse => 'Claim & use';

	/// en: 'Revert changes'
	String get yakiNip05Revert => 'Revert changes';

	/// en: 'Link wallet'
	String get linkWallet => 'Link wallet';

	/// en: 'Add wallet'
	String get addWallet => 'Add wallet';

	/// en: 'Create wallet'
	String get createWallet => 'Create wallet';

	/// en: 'No wallet linked yet.'
	String get noWalletsLinked => 'No wallet linked yet.';

	/// en: 'Wallets'
	String get wallets => 'Wallets';

	/// en: 'Lightning address updated on your profile'
	String get walletLinked => 'Lightning address updated on your profile';

	/// en: 'Wallet removed from this device'
	String get walletDeleted => 'Wallet removed from this device';

	/// en: 'The wallet was created but could not be saved on this device. Back up its connection now.'
	String get walletNotSaved => 'The wallet was created but could not be saved on this device. Back up its connection now.';

	/// en: 'Copy lightning address'
	String get copyLightningAddress => 'Copy lightning address';

	/// en: 'Copy connection string'
	String get copyNwc => 'Copy connection string';

	/// en: 'Delete wallet'
	String get deleteWallet => 'Delete wallet';

	/// en: 'Manage'
	String get manage => 'Manage';

	/// en: 'Export all wallets'
	String get exportAllWallets => 'Export all wallets';

	/// en: 'This only removes it from this device. The connection string cannot be issued again, so export it first.'
	String get deleteWalletLocalOnly => 'This only removes it from this device. The connection string cannot be issued again, so export it first.';

	/// en: 'Account and settings'
	String get desktopAccountSettings => 'Account and settings';

	/// en: 'Write article'
	String get desktopWriteArticle => 'Write article';

	/// en: 'Writing guide'
	String get desktopWritingGuide => 'Writing guide';

	/// en: 'Start with a clear title, then develop one idea at a time.'
	String get desktopGuideIntro => 'Start with a clear title, then develop one idea at a time.';

	/// en: 'Account drafts belong to the selected account.'
	String get desktopGuideDrafts => 'Account drafts belong to the selected account.';

	/// en: 'Planning an article'
	String get desktopGuidePlanning => 'Planning an article';

	/// en: 'Choose a reader, a main point, and supporting details.'
	String get desktopGuidePlanningBody => 'Choose a reader, a main point, and supporting details.';

	/// en: 'Example outline'
	String get desktopGuideExample => 'Example outline';

	/// en: 'Introduction · Details · Conclusion'
	String get desktopGuideOutline => 'Introduction · Details · Conclusion';

	/// en: 'View example outline'
	String get desktopGuideViewExample => 'View example outline';

	/// en: 'Results may be incomplete. Refresh to check again.'
	String get desktopContentMayBeIncomplete => 'Results may be incomplete. Refresh to check again.';

	/// en: 'A relay accepted the request. Final delivery is not confirmed; check the destination before retrying.'
	String get desktopRelayAccepted => 'A relay accepted the request. Final delivery is not confirmed; check the destination before retrying.';

	/// en: 'Could not confirm the send. The draft was not cleared. Check the destination before trying again.'
	String get desktopSendUnconfirmed => 'Could not confirm the send. The draft was not cleared. Check the destination before trying again.';

	/// en: 'Could not load content.'
	String get desktopContentLoadError => 'Could not load content.';

	/// en: 'Close workspace menu'
	String get desktopCloseMenu => 'Close workspace menu';

	/// en: 'Open workspace menu'
	String get desktopOpenMenu => 'Open workspace menu';

	/// en: 'Workspace'
	String get desktopWorkspace => 'Workspace';

	/// en: 'Close writing guide'
	String get desktopCloseGuide => 'Close writing guide';

	/// en: 'Open writing guide'
	String get desktopOpenGuide => 'Open writing guide';

	/// en: 'Resize panes'
	String get desktopResizePanes => 'Resize panes';

	/// en: '{{count}} pixels'
	String desktopPixels({required Object count}) => '${count} pixels';

	/// en: 'Refresh content'
	String get desktopRefreshContent => 'Refresh content';

	/// en: 'Add a zap goal'
	String get addZapGoal => 'Add a zap goal';

	/// en: 'Zap goal'
	String get zapGoalLabel => 'Zap goal';

	/// en: 'Set a target in sats and let people fund it with zaps.'
	String get zapGoalHelp => 'Set a target in sats and let people fund it with zaps.';

	/// en: 'Goal amount'
	String get zapGoalAmount => 'Goal amount';

	/// en: 'What is this goal for?'
	String get zapGoalDescription => 'What is this goal for?';

	/// en: 'Add an end date (optional)'
	String get zapGoalEndDate => 'Add an end date (optional)';

	/// en: 'Upgrade to Basic or Premium to set a goal above 1,000,000 sats.'
	String get zapGoalUpgrade => 'Upgrade to Basic or Premium to set a goal above 1,000,000 sats.';

	/// en: 'Add a Lightning address that supports Nostr zaps to create a goal.'
	String get zapGoalWalletRequired => 'Add a Lightning address that supports Nostr zaps to create a goal.';

	/// en: 'Enter a positive amount, a description, and a future end date if needed.'
	String get invalidZapGoal => 'Enter a positive amount, a description, and a future end date if needed.';

	/// en: 'Replace'
	String get replaceZapGoal => 'Replace';

	/// en: 'Keep goal'
	String get keepZapGoal => 'Keep goal';

	/// en: 'This goal will be removed when you publish. The sats you already received stay in your wallet.'
	String get zapGoalWillRemove => 'This goal will be removed when you publish. The sats you already received stay in your wallet.';

	/// en: 'The new goal will replace this one when you publish.'
	String get zapGoalWillReplace => 'The new goal will replace this one when you publish.';

	/// en: 'Goal reached'
	String get zapGoalReached => 'Goal reached';

	/// en: 'Progress can’t be verified'
	String get zapGoalUnverified => 'Progress can’t be verified';

	/// en: 'Ends on {{date}}'
	String zapGoalEnds({required Object date}) => 'Ends on ${date}';

	/// en: '{{received}} of {{target}} sats'
	String zapGoalTally({required Object received, required Object target}) => '${received} of ${target} sats';

	/// en: 'Contribute'
	String get contributeZapGoal => 'Contribute';

	/// en: 'sats'
	String get sats => 'sats';

	/// en: 'Zappers'
	String get zappers => 'Zappers';

	/// en: 'Clear date'
	String get clearDate => 'Clear date';

	/// en: 'Could not reach relays'
	String get relaysNotReached => 'Could not reach relays';

	/// en: 'We can’t open your account'
	String get storage_failure_title => 'We can’t open your account';

	/// en: 'YakiPro couldn’t read the key saved on this phone. This can be temporary, and nothing has been deleted.'
	String get storage_failure_body => 'YakiPro couldn’t read the key saved on this phone. This can be temporary, and nothing has been deleted.';

	/// en: 'Unlock your phone, then try again.'
	String get storage_failure_hint => 'Unlock your phone, then try again.';

	/// en: 'Still can’t open it. Restart your phone, then try again.'
	String get storage_failure_still => 'Still can’t open it. Restart your phone, then try again.';

	/// en: 'The account couldn’t be removed. Restart your phone, then try again.'
	String get storage_failure_not_removed => 'The account couldn’t be removed. Restart your phone, then try again.';

	/// en: 'Try again'
	String get storage_failure_retry => 'Try again';

	/// en: 'Remove account'
	String get storage_failure_remove => 'Remove account';

	/// en: 'Remove account from this phone?'
	String get storage_failure_confirm_title => 'Remove account from this phone?';

	/// en: 'Your saved key and wallet connections will be deleted from this phone. This can’t be undone.'
	String get storage_failure_confirm_desc => 'Your saved key and wallet connections will be deleted from this phone. This can’t be undone.';

	/// en: 'If you signed in with a private key and have no backup, you’ll lose access to the account for good.'
	String get storage_failure_confirm_backup => 'If you signed in with a private key and have no backup, you’ll lose access to the account for good.';

	/// en: 'Remove'
	String get storage_failure_confirm_button => 'Remove';

	/// en: 'Public'
	String get cm_public => 'Public';

	/// en: 'Invite only'
	String get cm_invite_only => 'Invite only';

	/// en: 'Subscribers'
	String get cm_subscribers => 'Subscribers';

	/// en: '{{number}} members'
	String cm_members({required Object number}) => '${number} members';

	/// en: '1 member'
	String get cm_one_member => '1 member';

	/// en: 'Included with your subscription'
	String get cm_included => 'Included with your subscription';

	/// en: 'Premium notes, articles and media'
	String get cm_included_posts => 'Premium notes, articles and media';

	/// en: 'Community'
	String get cm_community => 'Community';

	/// en: 'Your communities'
	String get cm_yours => 'Your communities';

	/// en: 'Communities'
	String get cm_tab => 'Communities';

	/// en: 'New community'
	String get cm_new => 'New community';

	/// en: 'No communities yet'
	String get cm_none_title => 'No communities yet';

	/// en: 'Give your subscribers a private place to talk, or open one for everyone. Members chat in YakiHonne.'
	String get cm_none_desc => 'Give your subscribers a private place to talk, or open one for everyone. Members chat in YakiHonne.';

	/// en: 'Couldn’t reach {{relay}}'
	String cm_unreachable({required Object relay}) => 'Couldn’t reach ${relay}';

	/// en: '{{number}} changes to sync'
	String cm_changes({required Object number}) => '${number} changes to sync';

	/// en: '1 change to sync'
	String get cm_one_change => '1 change to sync';

	/// en: '{{name}} has {{number}} changes to sync'
	String cm_banner({required Object name, required Object number}) => '${name} has ${number} changes to sync';

	/// en: '{{name}} has 1 change to sync'
	String cm_banner_one({required Object name}) => '${name} has 1 change to sync';

	/// en: '{{number}} people to add'
	String cm_to_add({required Object number}) => '${number} people to add';

	/// en: '1 person to add'
	String get cm_to_add_one => '1 person to add';

	/// en: '{{number}} to remove'
	String cm_to_remove({required Object number}) => '${number} to remove';

	/// en: '{{number}} invites to refill'
	String cm_to_refill({required Object number}) => '${number} invites to refill';

	/// en: '1 invite to refill'
	String get cm_to_refill_one => '1 invite to refill';

	/// en: 'Later'
	String get cm_later => 'Later';

	/// en: 'Review'
	String get cm_review => 'Review';

	/// en: 'Every price above includes everything in this list. Subscriber pages show it under your prices.'
	String get cm_included_note => 'Every price above includes everything in this list. Subscriber pages show it under your prices.';

	/// en: 'Your communities couldn’t be loaded'
	String get cm_included_unknown => 'Your communities couldn’t be loaded';

	/// en: 'Members'
	String get cm_members_title => 'Members';

	/// en: 'Active subscribers'
	String get cm_active_subscribers => 'Active subscribers';

	/// en: 'Waiting to join'
	String get cm_waiting_to_join => 'Waiting to join';

	/// en: 'Invites ready'
	String get cm_invites_ready => 'Invites ready';

	/// en: 'Sync {{number}} changes'
	String cm_sync({required Object number}) => 'Sync ${number} changes';

	/// en: 'Sync 1 change'
	String get cm_sync_one => 'Sync 1 change';

	/// en: 'The subscriber numbers couldn’t be loaded'
	String get cm_numbers_failed => 'The subscriber numbers couldn’t be loaded';

	/// en: 'Paid, waiting to be added'
	String get cm_paid_waiting => 'Paid, waiting to be added';

	/// en: 'Since {{date}}'
	String cm_since({required Object date}) => 'Since ${date}';

	/// en: 'Subscription ended'
	String get cm_sub_ended => 'Subscription ended';

	/// en: 'Ended {{date}}'
	String cm_ended({required Object date}) => 'Ended ${date}';

	/// en: 'Removed on {{date}}'
	String cm_removed_on({required Object date}) => 'Removed on ${date}';

	/// en: 'Settings'
	String get cm_settings => 'Settings';

	/// en: 'Part of my subscription'
	String get cm_part_of_sub => 'Part of my subscription';

	/// en: 'Shown on your subscribe page. Subscribers join with one tap.'
	String get cm_part_of_sub_desc => 'Shown on your subscribe page. Subscribers join with one tap.';

	/// en: 'This community is free. Turn this on to make it only for subscribers.'
	String get cm_free_note => 'This community is free. Turn this on to make it only for subscribers.';

	/// en: 'Sync when I open YakiPro'
	String get cm_auto_sync => 'Sync when I open YakiPro';

	/// en: 'You still approve each sync in your signer.'
	String get cm_auto_sync_desc => 'You still approve each sync in your signer.';

	/// en: 'Remove after a subscription ends'
	String get cm_remove_after => 'Remove after a subscription ends';

	/// en: 'Premium posts stop at once either way.'
	String get cm_remove_after_desc => 'Premium posts stop at once either way.';

	/// en: 'Right away'
	String get cm_right_away => 'Right away';

	/// en: 'At your next sync.'
	String get cm_right_away_desc => 'At your next sync.';

	/// en: 'After {{number}} days'
	String cm_after_days({required Object number}) => 'After ${number} days';

	/// en: 'Manage community'
	String get cm_manage => 'Manage community';

	/// en: 'Open in YakiHonne'
	String get cm_open_yakihonne => 'Open in YakiHonne';

	/// en: 'Chat with your members there'
	String get cm_open_yakihonne_desc => 'Chat with your members there';

	/// en: 'Access'
	String get cm_access => 'Access';

	/// en: 'Invites'
	String get cm_invites => 'Invites';

	/// en: 'Delete community'
	String get cm_delete => 'Delete community';

	/// en: 'Delete {{name}}?'
	String cm_delete_title({required Object name}) => 'Delete ${name}?';

	/// en: 'It disappears for everyone, with all its messages. This can’t be undone.'
	String get cm_delete_desc => 'It disappears for everyone, with all its messages. This can’t be undone.';

	/// en: 'Changes saved'
	String get cm_saved => 'Changes saved';

	/// en: 'Community deleted'
	String get cm_deleted => 'Community deleted';

	/// en: 'About'
	String get cm_about => 'About';

	/// en: 'Pictures are uploaded to your media server, like your profile picture.'
	String get cm_pictures_note => 'Pictures are uploaded to your media server, like your profile picture.';

	/// en: 'Choose a JPG, PNG, GIF or WebP image.'
	String get cm_image_types => 'Choose a JPG, PNG, GIF or WebP image.';

	/// en: 'Add a banner'
	String get cm_add_banner => 'Add a banner';

	/// en: 'Add a picture'
	String get cm_add_picture => 'Add a picture';

	/// en: 'Members only'
	String get cm_members_only => 'Members only';

	/// en: 'Members can post'
	String get cm_members_can_post => 'Members can post';

	/// en: 'Polls'
	String get cm_polls => 'Polls';

	/// en: 'Events'
	String get cm_events => 'Events';

	/// en: 'Zap goals'
	String get cm_zap_goals => 'Zap goals';

	/// en: 'Reactions'
	String get cm_reactions => 'Reactions';

	/// en: 'Make it public?'
	String get cm_make_public_title => 'Make it public?';

	/// en: 'Everyone will be able to read it, including older messages.'
	String get cm_make_public_desc => 'Everyone will be able to read it, including older messages.';

	/// en: 'Make public'
	String get cm_make_public => 'Make public';

	/// en: 'Anyone can read. Joining needs an invite link.'
	String get cm_invite_only_desc => 'Anyone can read. Joining needs an invite link.';

	/// en: 'Anyone can read and join.'
	String get cm_public_desc => 'Anyone can read and join.';

	/// en: 'Add someone: name or npub'
	String get cm_add_person => 'Add someone: name or npub';

	/// en: 'Add {{name}}?'
	String cm_add_title({required Object name}) => 'Add ${name}?';

	/// en: 'They become a member right away.'
	String get cm_add_desc => 'They become a member right away.';

	/// en: '{{name}} is a member now'
	String cm_member_added({required Object name}) => '${name} is a member now';

	/// en: 'Make {{name}} an admin?'
	String cm_make_admin_title({required Object name}) => 'Make ${name} an admin?';

	/// en: 'Admins can change roles, remove people and delete the community.'
	String get cm_make_admin_desc => 'Admins can change roles, remove people and delete the community.';

	/// en: 'Make admin'
	String get cm_make_admin => 'Make admin';

	/// en: 'Make moderator'
	String get cm_make_moderator => 'Make moderator';

	/// en: 'Remove role'
	String get cm_remove_role => 'Remove role';

	/// en: 'Remove from community'
	String get cm_remove_member => 'Remove from community';

	/// en: 'Remove {{name}}?'
	String cm_remove_member_title({required Object name}) => 'Remove ${name}?';

	/// en: 'They can’t come back with an invite. Someone who manages the community has to add them.'
	String get cm_remove_member_desc => 'They can’t come back with an invite. Someone who manages the community has to add them.';

	/// en: '{{name}} was removed'
	String cm_member_removed({required Object name}) => '${name} was removed';

	/// en: 'Role changed'
	String get cm_role_changed => 'Role changed';

	/// en: 'Anyone can join'
	String get cm_invites_public => 'Anyone can join';

	/// en: 'A public community doesn’t need invites. To use them, change it to invite only in Access.'
	String get cm_invites_public_desc => 'A public community doesn’t need invites. To use them, change it to invite only in Access.';

	/// en: 'Each link works once. Whoever opens it can join right away.'
	String get cm_invites_desc => 'Each link works once. Whoever opens it can join right away.';

	/// en: 'New invite link'
	String get cm_new_link => 'New invite link';

	/// en: 'The invites couldn’t be loaded'
	String get cm_invites_failed => 'The invites couldn’t be loaded';

	/// en: 'No invite links yet'
	String get cm_no_invites => 'No invite links yet';

	/// en: 'That didn’t work. Please try again.'
	String get cm_action_failed => 'That didn’t work. Please try again.';

	/// en: 'Invite link copied. It works once.'
	String get cm_invite_copied => 'Invite link copied. It works once.';

	/// en: 'Created {{date}}'
	String cm_created_on({required Object date}) => 'Created ${date}';

	/// en: 'The relay refused this.'
	String get cm_refused => 'The relay refused this.';

	/// en: 'Sign in to this relay first'
	String get cm_sign_in_needed => 'Sign in to this relay first';

	/// en: 'The relay didn’t answer. Please try again.'
	String get cm_no_answer => 'The relay didn’t answer. Please try again.';

	/// en: 'You can’t do this. Your role may have changed.'
	String get cm_not_allowed => 'You can’t do this. Your role may have changed.';

	/// en: 'Already a member'
	String get cm_already_member => 'Already a member';

	/// en: 'Admin'
	String get cm_admin => 'Admin';

	/// en: 'Moderator'
	String get cm_moderator => 'Moderator';

	/// en: 'It disappears for everyone, with all its messages. This can’t be undone. It is also taken out of your subscription.'
	String get cm_delete_sub_desc => 'It disappears for everyone, with all its messages. This can’t be undone. It is also taken out of your subscription.';

	/// en: 'Info'
	String get cm_info => 'Info';

	/// en: 'Only members can read it. To change who can join, turn off “Part of my subscription”.'
	String get cm_members_only_desc => 'Only members can read it. To change who can join, turn off “Part of my subscription”.';

	/// en: 'Only members can read it.'
	String get cm_members_only_read => 'Only members can read it.';

	/// en: 'To change who can join, turn off “Part of my subscription”.'
	String get cm_access_locked => 'To change who can join, turn off “Part of my subscription”.';

	/// en: 'Open settings'
	String get cm_open_settings => 'Open settings';

	/// en: '{{number}} of {{total}} invites ready for subscribers'
	String cm_codes_ready({required Object number, required Object total}) => '${number} of ${total} invites ready for subscribers';

	/// en: 'YakiPro gives them out when a subscriber joins. They aren’t listed here, because sharing one lets someone in without paying.'
	String get cm_codes_ready_desc => 'YakiPro gives them out when a subscriber joins. They aren’t listed here, because sharing one lets someone in without paying.';

	/// en: 'Invite someone for free'
	String get cm_invite_free => 'Invite someone for free';

	/// en: 'Your subscription couldn’t be checked, so nothing was deleted. Please try again.'
	String get cm_plans_unknown => 'Your subscription couldn’t be checked, so nothing was deleted. Please try again.';

	/// en: '{{name}} is deleted, but still in your subscription'
	String cm_still_in_plans({required Object name}) => '${name} is deleted, but still in your subscription';

	/// en: 'Your subscribe page may still show it. Try again to take it out.'
	String get cm_still_in_plans_desc => 'Your subscribe page may still show it. Try again to take it out.';

	/// en: 'The community couldn’t be loaded'
	String get cm_load_failed => 'The community couldn’t be loaded';

	/// en: 'Actions for {{name}}'
	String cm_actions({required Object name}) => 'Actions for ${name}';

	/// en: 'Create a community'
	String get cm_create_title => 'Create a community';

	/// en: 'Step {{index}} of {{total}}: basics'
	String cm_step_basics({required Object index, required Object total}) => 'Step ${index} of ${total}: basics';

	/// en: 'Step {{index}} of {{total}}: access'
	String cm_step_access({required Object index, required Object total}) => 'Step ${index} of ${total}: access';

	/// en: 'Step {{index}} of {{total}}: relay'
	String cm_step_relay({required Object index, required Object total}) => 'Step ${index} of ${total}: relay';

	/// en: 'Step {{index}} of {{total}}: review'
	String cm_step_review({required Object index, required Object total}) => 'Step ${index} of ${total}: review';

	/// en: 'Only your paying subscribers can read and post. They join with their subscription.'
	String get cm_subscribers_desc => 'Only your paying subscribers can read and post. They join with their subscription.';

	/// en: 'You need subscription plans first.'
	String get cm_needs_plans => 'You need subscription plans first.';

	/// en: 'Set up plans'
	String get cm_set_up_plans => 'Set up plans';

	/// en: 'Your plans couldn’t be loaded. Tap to try again.'
	String get cm_own_plans_failed => 'Your plans couldn’t be loaded. Tap to try again.';

	/// en: 'Your community is made, but it isn’t in your plans yet. Tap Create community to finish.'
	String get cm_not_in_plans => 'Your community is made, but it isn’t in your plans yet. Tap Create community to finish.';

	/// en: 'YakiHonne’s premium relay. Recommended.'
	String get cm_relay_premium => 'YakiHonne’s premium relay. Recommended.';

	/// en: 'From one of your communities.'
	String get cm_relay_yours => 'From one of your communities.';

	/// en: 'You can create here'
	String get cm_relay_can => 'You can create here';

	/// en: 'The relay answers when you create'
	String get cm_relay_asks => 'The relay answers when you create';

	/// en: 'Needs an invite to this relay'
	String get cm_relay_invite => 'Needs an invite to this relay';

	/// en: 'Needs a paid plan'
	String get cm_relay_plan => 'Needs a paid plan';

	/// en: 'No communities on this relay'
	String get cm_relay_no_groups => 'No communities on this relay';

	/// en: 'Doesn’t work with subscriptions'
	String get cm_relay_no_subs => 'Doesn’t work with subscriptions';

	/// en: 'The relay isn’t answering'
	String get cm_relay_offline => 'The relay isn’t answering';

	/// en: 'See plans'
	String get cm_see_plans => 'See plans';

	/// en: 'Relay'
	String get cm_relay => 'Relay';

	/// en: 'Messages, threads, polls, events, zap goals'
	String get cm_can_post_list => 'Messages, threads, polls, events, zap goals';

	/// en: 'Your signer will ask you to approve {{number}} events. Keep the app open until it’s done.'
	String cm_approve({required Object number}) => 'Your signer will ask you to approve ${number} events. Keep the app open until it’s done.';

	/// en: 'Your signer will ask you to approve {{number}} more events. Keep the app open until it’s done.'
	String cm_approve_more({required Object number}) => 'Your signer will ask you to approve ${number} more events. Keep the app open until it’s done.';

	/// en: 'Your signer will ask you to approve 1 more event. Keep the app open until it’s done.'
	String get cm_approve_one_more => 'Your signer will ask you to approve 1 more event. Keep the app open until it’s done.';

	/// en: 'Keep the app open until it’s done.'
	String get cm_keep_open => 'Keep the app open until it’s done.';

	/// en: 'Create community'
	String get cm_create => 'Create community';

	/// en: 'Your community is ready'
	String get cm_created => 'Your community is ready';

	/// en: 'It stopped partway. Tap Create community to continue where it left off.'
	String get cm_create_stopped => 'It stopped partway. Tap Create community to continue where it left off.';

	/// en: 'This relay doesn’t let you create a community.'
	String get cm_create_refused => 'This relay doesn’t let you create a community.';

	/// en: 'We couldn’t add you to this relay, so the community wasn’t created. Please try again later.'
	String get cm_create_not_joined => 'We couldn’t add you to this relay, so the community wasn’t created. Please try again later.';

	/// en: 'Sign in to {{relay}}?'
	String cm_sign_in_title({required Object relay}) => 'Sign in to ${relay}?';

	/// en: 'This relay asks who you are before you can create a community on it. You approve this in your signer.'
	String get cm_sign_in_desc => 'This relay asks who you are before you can create a community on it. You approve this in your signer.';

	/// en: 'Sign in'
	String get cm_sign_in => 'Sign in';

	/// en: 'Not now'
	String get cm_not_now => 'Not now';

	/// en: 'Sync {{name}}'
	String cm_sync_title({required Object name}) => 'Sync ${name}';

	/// en: 'Your signer will ask you to approve {{number}} events.'
	String cm_approvals({required Object number}) => 'Your signer will ask you to approve ${number} events.';

	/// en: 'Your signer will ask you to approve 1 event.'
	String get cm_approvals_one => 'Your signer will ask you to approve 1 event.';

	/// en: 'Your signer will ask you to approve {{number}} more events.'
	String cm_approvals_more({required Object number}) => 'Your signer will ask you to approve ${number} more events.';

	/// en: 'Your signer will ask you to approve 1 more event.'
	String get cm_approvals_one_more => 'Your signer will ask you to approve 1 more event.';

	/// en: 'Add {{number}} people who paid and are waiting'
	String cm_sync_add({required Object number}) => 'Add ${number} people who paid and are waiting';

	/// en: 'Add 1 person who paid and is waiting'
	String get cm_sync_add_one => 'Add 1 person who paid and is waiting';

	/// en: 'Remove {{number}} people whose subscription ended'
	String cm_sync_remove({required Object number}) => 'Remove ${number} people whose subscription ended';

	/// en: 'Remove 1 person whose subscription ended'
	String get cm_sync_remove_one => 'Remove 1 person whose subscription ended';

	/// en: 'Create {{number}} new invites (back to {{total}} ready)'
	String cm_sync_codes({required Object number, required Object total}) => 'Create ${number} new invites (back to ${total} ready)';

	/// en: 'Create 1 new invite (back to {{total}} ready)'
	String cm_sync_codes_one({required Object total}) => 'Create 1 new invite (back to ${total} ready)';

	/// en: 'Sign and sync'
	String get cm_sync_button => 'Sign and sync';

	/// en: 'Signing…'
	String get cm_signing => 'Signing…';

	/// en: 'All synced'
	String get cm_synced => 'All synced';

	/// en: 'Added: {{number}}'
	String cm_synced_added({required Object number}) => 'Added: ${number}';

	/// en: 'Removed: {{number}}'
	String cm_synced_removed({required Object number}) => 'Removed: ${number}';

	/// en: 'Invites ready: {{number}}'
	String cm_synced_codes({required Object number}) => 'Invites ready: ${number}';

	/// en: 'Everything is up to date.'
	String get cm_up_to_date => 'Everything is up to date.';

	/// en: 'Done'
	String get cm_done => 'Done';

	/// en: 'It wasn’t signed.'
	String get cm_not_signed => 'It wasn’t signed.';

	/// en: 'It took too long to sign. Please try again.'
	String get cm_too_slow => 'It took too long to sign. Please try again.';

	/// en: 'The relay refused: {{message}}'
	String cm_relay_refused({required Object message}) => 'The relay refused: ${message}';

	/// en: 'The relay accepted it, but YakiPro couldn’t save it. Try again; you won’t need to sign again.'
	String get cm_not_saved => 'The relay accepted it, but YakiPro couldn’t save it. Try again; you won’t need to sign again.';

	/// en: 'Another admin already manages subscriptions for this community. Take it out of your subscription, because subscribers can’t join it.'
	String get cm_other_creator => 'Another admin already manages subscriptions for this community. Take it out of your subscription, because subscribers can’t join it.';

	/// en: 'This community is public now, so it can’t have invites. Turn “Part of my subscription” off and on again to make it private.'
	String get cm_now_public => 'This community is public now, so it can’t have invites. Turn “Part of my subscription” off and on again to make it private.';

	/// en: 'Your subscription couldn’t be checked. Please try again.'
	String get cm_own_plans_unknown => 'Your subscription couldn’t be checked. Please try again.';

	/// en: 'Your subscription is signed, but not sent yet. Try again; you won’t need to sign it again.'
	String get cm_plans_not_sent => 'Your subscription is signed, but not sent yet. Try again; you won’t need to sign it again.';

	/// en: 'The relay didn’t make it private, so it wasn’t added to your subscription.'
	String get cm_not_private => 'The relay didn’t make it private, so it wasn’t added to your subscription.';

	/// en: 'Make {{name}} part of your subscription?'
	String cm_sub_on_title({required Object name}) => 'Make ${name} part of your subscription?';

	/// en: 'It becomes private: only members can read and post. Current members stay, and you can remove people in Manage community. Invite links you already shared keep working until they’re used.'
	String get cm_sub_on_desc => 'It becomes private: only members can read and post. Current members stay, and you can remove people in Manage community. Invite links you already shared keep working until they’re used.';

	/// en: 'Make it private'
	String get cm_sub_on_private => 'Make it private';

	/// en: 'Add it to your subscription'
	String get cm_sub_on_plans => 'Add it to your subscription';

	/// en: 'Create {{number}} invites'
	String cm_sub_on_codes({required Object number}) => 'Create ${number} invites';

	/// en: 'Create 1 invite'
	String get cm_sub_on_codes_one => 'Create 1 invite';

	/// en: 'Make it part of my subscription'
	String get cm_sub_on_button => 'Make it part of my subscription';

	/// en: 'Take {{name}} out of your subscription?'
	String cm_sub_off_title({required Object name}) => 'Take ${name} out of your subscription?';

	/// en: 'Subscribers can no longer join with their subscription, and syncing stops. Current members stay.'
	String get cm_sub_off_desc => 'Subscribers can no longer join with their subscription, and syncing stops. Current members stay.';

	/// en: 'Keep it private'
	String get cm_keep_private => 'Keep it private';

	/// en: 'Only members can read. New people need an invite link.'
	String get cm_keep_private_desc => 'Only members can read. New people need an invite link.';

	/// en: 'Make it public'
	String get cm_become_public => 'Make it public';

	/// en: 'Take it out'
	String get cm_sub_off_button => 'Take it out';

	/// en: 'Its relay doesn’t work with subscriptions.'
	String get cm_relay_no_subs_note => 'Its relay doesn’t work with subscriptions.';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'desktopNoteDraftSaveFailed' => 'Draft could not be saved. Keep this editor open and retry.',
			'app_name' => 'Yaki Pro',
			'hello' => 'Hello World',
			'somethingWentWrong' => 'Something went wrong !',
			'uploadingImage' => 'Uploading image...',
			'errorSelectingMedia' => 'Error selecting media',
			'errorUploadingMedia' => 'Error uploading media',
			'saveImageGallery' => 'Image saved to gallery',
			'errorSavingImage' => 'Error saving image',
			'saveVideoGallery' => 'Video saved to gallery',
			'errorSavingVideo' => 'Error saving video',
			'errorSharingMedia' => 'Error sharing media',
			'errorCopyImage' => 'Error copying image',
			'copyImageGallery' => 'Image copied to gallery',
			'fetchingUserInboxRelays' => 'Fetching user inbox relays...',
			'fetchingUserOutboxRelays' => 'Fetching user outbox relays...',
			'image' => 'image',
			'video' => 'video',
			'notes' => 'notes',
			'pinned' => 'pinned',
			'replies' => 'replies',
			'mentions' => 'mentions',
			'articles' => 'articles',
			'curations' => 'curations',
			'smartWidgets' => 'smart widgets',
			'all' => 'all',
			'videos' => 'videos',
			'pictures' => 'pictures',
			'openUrl' => 'Open URL',
			'openUrlDesc' => ({required Object url}) => 'Are you sure you want to open ${url}?',
			'open' => 'Open',
			'inaccessibleLink' => 'Inaccessible link',
			'userHasBeenMuted' => 'User has been muted',
			'threadMuted' => 'Thread muted',
			'userHasBeenUnmuted' => 'User has been unmuted',
			'threadUnmuted' => 'Thread unmuted',
			'commentHidden' => 'Comment hidden',
			'seeMore' => 'See more',
			'setValidKey' => 'Please set a valid key',
			'scheduleYourPost' => 'Schedule your post',
			'scheduleYourPostDesc' => 'Choose a date and time to publish this post',
			'clear' => 'Clear',
			'relaySetCreated' => 'Relay set created',
			'errorOnUpdatingRelaySet' => 'Error updating relay set',
			'errorOnCreatingRelaySet' => 'Error creating relay set',
			'errorGeneratingEvent' => 'Error generating event',
			'relaySetDeleted' => 'Relay set deleted',
			'errorDeletingRelaySet' => 'Error deleting relay set',
			'relaysListUpdated' => 'Relays list updated',
			'errorUpdatingRelaysList' => 'Error updating relays list',
			'loggingIn' => 'Logging in',
			'loggingOut' => 'Logging out',
			'logoutKeyNotRemoved' => 'You are signed out, but your key could not be removed from this device yet. Reopen the app to try again.',
			'disconnecting' => 'Disconnecting',
			'invalidHexKey' => 'Invalid key format',
			'warning' => 'Warning',
			'accountDeleted' => 'This account has been deleted',
			'ok' => 'OK',
			'deleteWalletConfirmation' => 'Make sure to back up your wallet before deleting',
			'cancel' => 'Cancel',
			'nwcCopied' => 'Copied',
			'deleteAccount' => 'Delete account',
			'delete' => 'Delete',
			'deleteAccountDesc' => 'Type DELETE to confirm account deletion. This action cannot be undone',
			'deleteAccountMessage' => 'Your account has been successfully deleted',
			'exit' => 'Exit',
			'typeDelete' => 'Type DELETE',
			'invalidInput' => 'Invalid input',
			'invalidPrivateKey' => 'Invalid private key',
			'relayingStuff' => 'Fetching relays',
			'amberNotInstalled' => 'Amber is not installed',
			'errorAmber' => 'Failed to connect with Amber',
			'alreadyLoggedIn' => 'Already logged in',
			'loggedIn' => 'Logged in',
			'attemptConnectAmber' => 'Could not connect with Amber',
			'invalidUrl' => 'Invalid URL',
			'serverExists' => 'Server already exists',
			'errorAddingBlossom' => 'Error adding server',
			'errorSelectBlossom' => 'Error selecting server',
			'errorDeleteBlossom' => 'Error deleting server',
			'errorUploadingImage' => 'Error uploading image',
			'downloadingVideo' => 'Downloading video',
			'copy' => 'Copy',
			'share' => 'Share',
			'adjustVolume' => 'Adjust volume',
			'adjustSpeed' => 'Adjust speed',
			'errorLoadingVideo' => 'Error loading video',
			'login_connectToYakiPro' => 'Connect to YakiPro',
			'login_chooseSignInMethod' => 'Choose how you\'d like to sign in',
			'login_eyebrow' => 'Decentralized identity',
			'login_builtOnNostr' => '✦ Built on Nostr',
			'login_tagline' => 'Your keys.\nYour writing.\nYour audience.',
			'login_platformDesc' => 'YakiPro is a creator platform built on the Nostr protocol.\nNo accounts. No servers holding your content. Just your key.',
			'login_factSelfSovereign' => 'Self-sovereign identity',
			'login_factLightning' => 'Lightning payments',
			'login_factCensorshipResistant' => 'Censorship-resistant',
			'login_factRelayRedundant' => 'Relay-redundant',
			'login_keyStored' => 'Your key is stored securely on device and never shared.',
			'login_methodPrivateKey' => 'Private Key',
			'login_methodPrivateKeySub' => 'nsec / npub / hex',
			'login_methodAmber' => 'Amber',
			'login_methodAmberSub' => 'NIP-07 signer',
			'login_methodRemoteSigner' => 'Remote Signer',
			'login_methodRemoteSignerSub' => 'bunker:// URL',
			'login_keyDesc' => 'Paste your nsec, npub, or raw hex key to connect. Read-only mode is available with a public key.',
			'login_keyHint' => 'nsec1… or npub1… or hex',
			'login_connectWithKey' => 'Connect with key →',
			'login_pasteKey' => 'Paste key',
			'login_amberDesc' => 'Sign in with Amber, a NIP-07 external signer for Android. Your keys never leave the Amber app.',
			'login_amberDetected' => 'Amber detected',
			'login_connectWithAmber' => 'Connect with Amber →',
			'login_bunkerDesc' => 'Connect via a NIP-46 remote signer. Compatible with nsecBunker, Nostr Connect, and similar tools.',
			'login_bunkerHint' => 'bunker://…',
			'login_connectViaBunker' => 'Connect via bunker →',
			'login_scanQr' => 'Scan this QR with your signer app, or paste a bunker:// URL below.',
			'login_or' => 'or',
			'login_qrUrlCopied' => 'Connection URL copied',
			'signup_method' => 'Create an account',
			'signup_methodSub' => 'Name and picture, nothing else',
			'signup_orSignUp' => 'or sign up',
			'signup_desc' => 'Pick a name and a picture. A new Nostr key is generated for you on this device.',
			'signup_nameHint' => 'Your name',
			'signup_addPicture' => 'Add picture',
			'signup_editPicture' => 'Edit picture',
			'signup_createAccount' => 'Create account →',
			'signup_haveAccount' => 'Already have a key? Sign in →',
			'login_failed_no_answer' => 'We couldn\'t reach YakiPro. Your account is saved on this device. Check your connection and try again.',
			'login_failed_refused' => 'YakiPro didn\'t accept this sign-in. Your account is saved on this device. Check that its date and time are right, then try again.',
			'login_failed_signer' => 'Your signer didn\'t answer. Open it, then try again.',
			'login_session_ended' => 'Your session has ended. Your account is still on this device.',
			'login_sign_in_again' => 'Sign in again',
			'offline_notice' => 'Not connected to YakiPro. Your plan and AI tools are not available right now.',
			'save_key_title' => 'Save your key',
			'save_key_desc' => 'This key is your account. We don\'t have a copy and can\'t reset it. If you lose it, you lose the account.',
			'save_key_file' => 'Save the key file',
			'save_key_file_saved' => 'Key file saved',
			'save_key_create' => 'I saved it, create my account',
			'save_key_later' => 'Do it later',
			'logout_save_title' => 'Save your key first',
			'logout_save_desc' => 'Logging out removes your key from this device. Without it, nobody can open this account again, not even us.',
			'logout_save_key' => 'Your secret key',
			'logout_save_key_desc' => 'Opens your account in YakiPro and other Nostr apps',
			'logout_save_wallet' => '1 wallet connection',
			'logout_save_wallets' => ({required Object count}) => '${count} wallet connections',
			'logout_save_wallets_desc' => 'Anyone who has them can spend your funds',
			'logout_save_file' => 'Save the backup file',
			'logout_save_file_saved' => 'Backup file saved',
			'logout_save_confirm' => 'I have the file, log out',
			'logout_save_change' => 'I have the file, change user',
			'logout_save_have_key' => 'I already have my key',
			'logout_amber_desc' => 'Your key stays in Amber. To come back, log in with Amber again.',
			'logout_signer_desc' => 'Your key stays in your remote signer. To come back, connect it again.',
			'logout_google_desc' => 'Your key is not on this device. To come back, log in with Google again.',
			'backup_file_note' => 'YakiPro backup. Keep this file private: anyone who has it can use your account and spend from your wallets.',
			'backup_failed' => 'The file could not be saved. Please try again.',
			'loginWithGoogle' => 'Login with Google',
			'recoverWithGoogle' => 'Recover via Google',
			'settings_manage_google' => 'Manage',
			'googleManageTitle' => 'Manage Google sign-in',
			'googleManageDesc' => 'Recover your private key or unlink your account.',
			'googleManageRecover' => 'Recover',
			'googleManageRecoverDesc' => 'Reconstruct your private key from the shards held by operators.',
			'googleManageUnlink' => 'Unlink',
			'googleManageUnlinkDesc' => 'Remove this account from the central. Sign back in with your private key.',
			'pomUnlinkTitle' => 'Unlink account',
			'pomUnlinkIntro' => 'First recover your private key and copy it — you\'ll need it to sign back in after unlinking.',
			'pomUnlinkContinue' => 'I\'ve saved my key — continue',
			'pomUnlinkConfirmTitle' => 'Unlink this account?',
			'pomUnlinkConfirmDesc' => ({required Object host}) => 'Your account will be removed from ${host}. You\'ll be signed out and must sign back in with your private key.',
			'pomUnlinkConfirmAction' => 'Unlink',
			'pomUnlinkProgress' => 'Unlinking your account…',
			'pomUnlinkSuccess' => 'Account unlinked. You\'ve been signed out.',
			'pomUnlinkFailed' => 'Couldn\'t unlink your account. Please try again.',
			'pomSignInWithGoogle' => 'Sign in with Google',
			'pomLoginDesc' => 'Sign in using your Google account via the Pomegranate protocol',
			'pomAuthenticating' => 'Authenticating with Google…',
			'pomCheckingAccount' => 'Checking account…',
			'pomCreatingAccount' => 'Creating account…',
			'pomNewAccountTitle' => 'Save your private key',
			'pomSaveKeyDesc' => 'Your private key has been generated. Save it securely before creating your account.',
			'pomCreateAccount' => 'Create Account',
			'pomTokenExpired' => 'Google session expired. Please try again.',
			'pomAccountTimeout' => 'Account confirmation timed out. Please try again.',
			'pomKeyCopied' => 'Private key copied',
			'pomRecoverTitle' => 'Recover Private Key',
			'pomRecoverDesc' => ({required Object threshold, required Object total}) => 'Connect to operator servers to recover your private key. You need ${threshold} of ${total} shards.',
			'pomRecoverShard' => 'Recover shard',
			'pomShardCollected' => 'Shard collected',
			'pomShardsProgress' => ({required Object collected, required Object threshold}) => '${collected}/${threshold} shards collected',
			'pomRecoverSuccess' => 'Private key recovered',
			'pomServerTitle' => 'Identity central',
			'pomServerDesc' => 'Your account lives on this central. You can use ours, another provider, or your own.',
			'pomServerDefault' => 'Default',
			'pomServerSuggested' => 'Suggested',
			'pomServerCustom' => 'Custom',
			'pomServerCustomHint' => 'https://auth.example.com',
			'pomServerInvalid' => 'Enter a valid https:// address',
			'pomServerChange' => 'Change',
			'pomFoundElsewhereTitle' => 'Choose your identity',
			'pomFoundElsewhereDesc' => 'This Google account already has identities set up. Connect to one of them, or create another.',
			'pomNotYou' => 'Not you?',
			'pomNotYouDesc' => 'Set up a different identity',
			'pomSearchingSetup' => 'Looking for an existing account…',
			'pomKeyChoiceTitle' => 'Choose your key',
			'pomKeyChoiceDesc' => 'This key is your Nostr identity. It is split across the operator servers so it can be recovered.',
			'pomKeyGenerate' => 'Generate a new key',
			'pomKeyGenerateDesc' => 'Recommended. Creates a brand new identity.',
			'pomKeyOwn' => 'Use my own key',
			'pomKeyOwnDesc' => 'Import an existing nsec or hex private key.',
			'pomKeyOwnHint' => 'nsec1… or 64-character hex',
			'pomKeyInvalid' => 'Not a valid nsec or hex private key',
			'pomKeyExistingWarning' => ({required Object count}) => 'This key already has a Nostr identity. Shards of it will be stored with ${count} operator servers.',
			'pomContinue' => 'Continue',
			'pomExportKey' => 'Export to file',
			'pomExportError' => 'Could not export the key',
			'pomAdvancedOptions' => 'Advanced options',
			'pomOperatorsTitle' => 'Operators',
			'pomOperatorsDesc' => 'Your key is split across these servers. None of them can use it alone, and you can recover it from any few of them.',
			'pomOperatorAddHint' => 'Add operator URL',
			'pomOperatorAdd' => 'Add',
			'pomOperatorRecommended' => 'Recommended',
			'pomOperatorInvalid' => 'Enter a valid https:// address',
			'pomOperatorDuplicate' => 'That operator is already in the list',
			'pomThresholdTitle' => 'Signing threshold',
			'pomThresholdDesc' => ({required Object total}) => 'of ${total} operators must agree to sign',
			'pomStepPreparingKey' => 'Preparing key',
			'pomStepSplittingSecret' => 'Splitting secret',
			'pomStepRegisteringCentral' => ({required Object host}) => 'Registering with ${host}',
			'pomStepRegisteringOperator' => ({required Object host}) => 'Registering with ${host}',
			'pomStepPublishingSetup' => 'Publishing setup',
			'pomStepConfirmingAccount' => 'Confirming account',
			'pomStepSigningIn' => 'Signing you in',
			'pomStepFindingAccount' => 'Looking for your account',
			'pomSettingUpTitle' => 'Setting up your account',
			'pomSigningInTitle' => 'Hang on there',
			'pomSetupFailedTitle' => 'Something went wrong',
			'pomWelcomeBack' => 'Welcome back',
			'nav_analytics' => 'Analytics',
			'nav_content' => 'Content',
			'nav_media' => 'Media',
			'nav_plans' => 'Subscription plans',
			'plans_tab' => 'Plans',
			'manage_subs_tab' => 'Manage subs',
			'plans_payment_providers' => 'Payment providers',
			'plans_fiat_stripe' => 'Received fiat',
			'plans_connect_stripe' => 'Connect Stripe',
			'plans_stripe_dashboard' => 'Manage account',
			'plans_finish_setup' => 'Finish Setup',
			'plans_finish_setup_failed' => 'Failed to get setup link. Please try again.',
			'plans_lightning' => 'Received lightning',
			'plans_lightning_subtitle' => 'Accept SATS payments',
			'plans_pricing_tiers' => 'Pricing tiers',
			'plans_save' => 'Save',
			'plans_save_success' => 'Plans saved successfully',
			'plans_save_failed' => 'Failed to save plans',
			'plans_not_loaded' => 'Your current plans couldn\'t be loaded, so nothing was changed. Check your connection and try again.',
			'plans_lightning_not_loaded' => 'Your Lightning prices couldn\'t be loaded',
			'plans_fiat_not_loaded' => 'Your card prices couldn\'t be loaded',
			'plans_not_published' => 'Your subscribe page isn\'t up to date yet. Tap Save to try again.',
			'plans_delete_title' => 'Delete tier?',
			'plans_delete_desc' => 'This will permanently remove the pricing tier. Existing subscribers keep their plan.',
			'plans_delete_confirm' => 'Delete',
			'plans_add' => 'Add',
			'plans_name' => 'Name',
			'plans_amount' => 'Amount',
			'plans_discount' => 'Discount %',
			'plans_interval' => 'Interval',
			'plans_interval_week' => 'week',
			'plans_interval_month' => 'month',
			'plans_interval_3_months' => '3 months',
			'plans_interval_6_months' => '6 months',
			'plans_interval_year' => 'year',
			'plans_no_tiers' => 'No pricing tiers yet',
			'plans_no_methods' => 'No payment methods enabled',
			'plans_no_methods_desc' => 'Enable Fiat or Lightning above to start creating subscription tiers.',
			'plans_lightning_note' => 'Lightning subscribers manage their own renewals manually.',
			'plans_connect_stripe_title' => 'Connect Stripe',
			'plans_connect_stripe_desc' => 'Select your country to set up your Stripe account.',
			'plans_country' => 'Country',
			'plans_connect' => 'Connect',
			'plans_per_interval' => ({required Object interval}) => '/ ${interval}',
			'plans_discount_off' => ({required Object percent}) => '${percent}% off',
			'plans_subscriber_mgmt' => 'Subscriber Management',
			'nav_settings' => 'Settings',
			'nav_subscribers' => 'Subscribers',
			'relays_title' => 'Premium relays',
			'relays_new_btn' => 'New relays',
			'relays_empty' => 'No premium relays found',
			'relays_premium_relays' => 'Premium Relays (NIP-63)',
			'relays_no_premium' => 'No premium relays found',
			'relays_added' => 'Already added',
			'relays_add' => 'Add relay',
			'relays_join' => 'Join',
			'relays_allow_delegation' => 'Allow delegation',
			'relays_delegated' => 'Delegated',
			'relays_not_supported' => 'subscription not supported',
			'relays_join_title' => 'Request to join relay',
			'relays_join_desc' => 'An invitation code is required, ask a member to get it for you',
			'relays_invite_code' => 'Invitation code',
			'relays_join_btn' => 'Join relay',
			'relays_add_success' => 'Relay added successfully',
			'relays_add_failed' => 'Failed to add relay',
			'relays_join_failed' => 'Failed to join relay',
			'relays_delegation_success' => 'Delegation allowed',
			'relays_delegation_failed' => 'Failed to allow delegation',
			'relays_remove_title' => 'Remove relay?',
			'relays_remove_desc' => 'This will remove the relay from your list.',
			'relays_remove_confirm' => 'Remove',
			'relays_remove_failed' => 'Failed to remove relay',
			'relays_featured_badge' => 'Recommended',
			'relays_featured_title' => 'Yakihonne Premium',
			'relays_featured_desc' => 'Delegate relay access to Yakihonne and your paying subscribers are handled automatically. Your keys stay yours.',
			'relays_featured_join' => 'Join relay',
			'relays_featured_joining' => 'Setting up…',
			'relays_featured_active' => 'Active',
			'relays_featured_success' => 'Premium relay is ready',
			'relays_featured_failed' => 'Setup failed, please try again',
			'subs_delegated_setup_title' => 'Heads up!',
			'subs_delegated_setup_desc' => 'You have payment methods enabled, make sure to allow auto-management so people can subscribe automatically',
			'subs_delegated_setup_btn' => 'Allow auto-management',
			'subs_tab_delegated' => 'Delegated',
			'subs_tab_direct' => 'Direct',
			'subs_tab_payments' => 'Payments',
			'subs_tour_skip' => 'Skip',
			'subs_tour_previous' => 'Previous',
			'subs_tour_next' => 'Next',
			'subs_tour_done' => 'Got it',
			'subs_tour_relay_title' => 'Premium posts need a premium relay',
			'subs_tour_relay_subtitle' => 'Only relays with the crown can hold them.',
			'subs_tour_invite_title' => 'Most need an invite',
			'subs_tour_invite_subtitle' => 'Tap Join relay and paste the operator\'s code.',
			'subs_tour_autojoin_title' => 'You\'re already in ours',
			'subs_tour_autojoin_subtitle' => 'Your plan joins you automatically. Nothing to do.',
			'subs_tour_delegation_title' => 'Allow delegation once',
			'subs_tour_delegation_subtitle' => 'After that, subscribers are added and removed for you.',
			'subs_tour_tabs_title' => 'Three views of your subscribers',
			'subs_tour_tabs_subtitle' => 'Who paid, who you comped, and what you earned.',
			'subs_tour_mock_join_relay' => 'Join relay',
			'subs_tour_mock_member' => 'Member',
			'subs_tour_mock_invitation_code' => 'Invitation code',
			'subs_tour_mock_your_subscribers' => 'Your subscribers',
			'subs_tour_mock_added_for_you' => 'added for you',
			'subs_tour_mock_active' => 'Active',
			'subs_tour_mock_canceling' => 'Canceling',
			'subs_payments_empty' => 'No payments yet. Subscriber payments will appear here.',
			'subs_payment_amount' => 'Amount',
			'subs_payment_subscription' => 'Subscription',
			'subs_payment_method' => 'Payment method',
			'subs_payment_renews_on' => 'Renews on',
			'subs_payment_cancels_on' => 'Cancels on',
			'subs_payment_last_paid' => 'Last paid',
			'subs_payment_paid_by' => 'Paid by',
			'subs_details' => 'Details',
			'subs_payment_invoices' => 'Paid invoices',
			'subs_delegated_empty' => 'No delegated subscribers yet. They will appear here once they join via relay.',
			'subs_direct_title' => 'Direct subscribers',
			'subs_direct_empty' => 'No direct subscribers yet. Add someone to grant them direct access.',
			'subs_remove_title' => 'Remove subscriber?',
			'subs_remove_desc' => 'This will revoke their direct access.',
			'subs_remove_confirm' => 'Remove',
			'subs_remove_failed' => 'Failed to remove subscriber.',
			'subs_add_title' => 'Add Direct Subscriber',
			'subs_add_hint' => 'Search by name, npub, or hex pubkey',
			'subs_no_results' => 'No users found.',
			'subs_add_btn' => 'Add',
			'subs_add_failed' => 'Failed to add subscriber.',
			'content_title' => 'My published content',
			'content_subtitle' => 'Manage your published content',
			'content_tab_notes' => 'Notes',
			'content_tab_articles' => 'Articles',
			'content_filter_published' => 'Published',
			'content_filter_drafts' => 'Drafts',
			'content_filter_live' => 'Published',
			'content_filter_scheduled' => 'Scheduled',
			'content_filter_premium' => 'Premium',
			'content_empty_notes' => 'No notes found',
			'content_empty_articles' => 'No published articles found',
			'content_empty_drafts' => 'No drafts found',
			'content_all_loaded' => 'All content loaded',
			'content_copy_id' => 'Copy ID',
			'content_copy_content' => 'Copy content',
			'content_copy_link' => 'Copy link',
			'content_share' => 'Share',
			'content_delete_note' => 'Delete note',
			'content_delete_article' => 'Delete article',
			'content_delete_draft' => 'Delete draft',
			'content_delete_note_title' => 'Delete note?',
			'content_delete_article_title' => 'Delete article?',
			'content_delete_draft_title' => 'Delete draft?',
			'content_delete_note_desc' => 'This will publish a deletion event. The note may still appear on some relays.',
			'content_delete_article_desc' => 'This will publish a deletion event. The article may still appear on some relays.',
			'content_delete_draft_desc' => 'This will publish a deletion event. The draft may still appear on some relays.',
			'article_editor_delete_draft_desc' => 'This will publish a deletion event and erase the article content, AI discussion, and Second Reader feedback for this draft. The draft may still appear on some relays.',
			'article_editor_discard_changes_desc' => 'Your unsaved changes, the AI discussion and the Second Reader feedback will be erased. The article goes back to its last saved version.',
			'content_note_deleted' => 'Note deleted',
			'content_article_deleted' => 'Article deleted',
			'content_draft_deleted' => 'Draft deleted',
			'content_delete_failed' => 'Failed to delete',
			'content_id_copied' => 'ID copied',
			'content_content_copied' => 'Content copied',
			'content_link_copied' => 'Link copied',
			'content_premium' => 'Premium',
			'content_loading' => 'Loading content...',
			'content_unsupported_kind' => 'Unsupported event',
			'article_detail_published' => 'Published',
			'article_detail_draft' => 'Draft',
			'article_detail_reading_time' => ({required Object minutes}) => '${minutes} min read',
			'article_detail_no_content' => 'No content available.',
			'article_detail_share' => 'Share article',
			'article_detail_copy_link' => 'Copy link',
			'article_detail_link_copied' => 'Link copied',
			'article_detail_open_in_browser' => 'Open in browser',
			'drawer_settings' => 'Settings',
			'drawer_yaki_points' => 'Yaki Points',
			'points_title' => 'Yaki Points',
			'points_your_points' => 'Your Points',
			'points_xp' => 'XP',
			'points_level' => 'Level',
			'points_level_value' => ({required Object level}) => 'Level ${level}',
			'points_next_level' => 'to next level',
			'points_tiers' => 'Tiers',
			'points_current_tier' => 'Current',
			'points_one_time_rewards' => 'One-time Rewards',
			'points_repeated_rewards' => 'Recurring Rewards',
			'points_completed' => 'Completed',
			'points_on_cooldown' => 'On cooldown',
			'points_xp_suffix' => 'XP',
			'points_error' => 'Failed to load points. Pull to refresh.',
			'points_empty' => 'No points data available.',
			'points_whats_this' => 'What\'s this?',
			'points_consumed_points' => 'Consumed points',
			'points_points' => 'Points',
			'points_min' => 'min',
			'points_gain' => 'Gain',
			'points_for_name' => ({required Object name}) => 'for ${name}',
			'points_last_gained' => ({required Object date}) => 'Last gained: ${date}',
			'points_attempts_remained' => 'Attempts remained ',
			'points_level_number' => ({required Object number}) => 'Level ${number}',
			'points_levels_required' => ({required Object number}) => '${number} levels required',
			'points_unlocked' => 'Unlocked',
			'points_locked' => 'Locked',
			'points_got_it' => 'Got it!',
			'points_remaining' => ({required Object number}) => '${number} remaining',
			'points_perks1' => 'Redeem a subscription plan',
			'points_perks_desc1' => 'Spend your points to unlock Basic or Premium subscription plans and their perks.',
			'points_perks2' => 'Publish paid notes',
			'points_perks_desc2' => 'Cover the fee for a paid note with your points instead of paying in SATs.',
			'points_perks3' => 'Redeem points for SATs',
			'points_perks_desc3' => 'Request a redeem code once you\'re eligible and cash it out to your lightning address.',
			'points_consumable_title' => 'Yakihonne\'s Consumable Points',
			'points_consumable_desc' => 'Your points are consumable and can be spent across the platform. Here\'s what you can do with them:',
			'points_start_earning' => 'Start earning and make the most of your Yaki Points 🎉',
			'points_redeem_codes' => 'Redeem Codes',
			'points_request_code' => 'Request Code',
			'points_request_login' => 'Log in to your Yaki Chest to create a redeem code',
			'points_insufficient_code' => 'Your available points are not enough to create a redeem code',
			'points_request_limit' => 'You\'ve reached the limit for creating redeem codes right now',
			'points_no_codes' => 'No codes yet',
			'points_code_use' => 'Use',
			'points_code_used' => 'redeemed',
			'points_code_unused' => 'unused',
			'points_enter_lightning' => 'Enter lightning address to receive sats',
			'points_redeem_success' => 'Sats sent successfully',
			'points_request_success' => 'Code requested',
			'points_redeem_action' => 'Receive Sats',
			'points_redeem_error' => 'Failed to redeem code',
			'points_request_error' => 'Failed to request code',
			'drawer_premium_badge' => 'Premium',
			'drawer_points_label' => 'points',
			'trial_banner_label' => 'Free trial',
			'trial_banner_one_day' => '1 day',
			'trial_banner_days' => ({required Object days}) => '${days} days',
			'trial_banner_left' => 'left',
			'trial_banner_upgrade' => 'Upgrade',
			'trial_upgrade_now' => 'Upgrade now',
			'drawer_plan_basic' => 'Basic',
			'media_title' => 'Media',
			'media_all_servers' => 'All servers',
			'media_no_servers' => 'No Blossom servers configured',
			'media_no_servers_desc' => 'Add a Blossom server in Settings to start managing your media.',
			'media_yakipro_server_title' => 'Use the YakiPro Blossom server',
			'media_yakipro_server_desc' => 'Your plan includes blossom.yakihonne.com. Add it and make it your default upload server.',
			'media_yakipro_server_action' => 'Add',
			'media_empty' => 'No media found',
			'media_upload' => 'Upload',
			'media_consumed_storage' => 'Consumed storage',
			'media_search_hint' => 'Search by type or hash...',
			'media_grid_view' => 'Grid view',
			'media_list_view' => 'List view',
			'media_upload_title' => 'Upload media',
			'media_pick_file' => 'Tap to select a file',
			'media_video_selected' => 'Video selected',
			'media_servers_label' => 'Upload to',
			'media_uploading' => 'Uploading...',
			'media_upload_success' => 'Upload successful',
			'media_upload_failed' => 'Upload failed',
			'media_delete_title' => 'Delete file?',
			'media_delete_desc' => 'This will remove the file from the selected server(s).',
			'media_delete_success' => 'File deleted',
			'media_delete_failed' => 'Failed to delete',
			'media_mirror_success' => 'File mirrored',
			'media_mirror_failed' => 'Failed to mirror',
			'media_mirroring' => 'Mirroring...',
			'media_copy_url' => 'Copy URL',
			'media_copy_hash' => 'Copy hash',
			'media_view' => 'View',
			'media_download' => 'Download',
			'media_mirror' => 'Mirror',
			'media_delete' => 'Delete',
			'media_url_copied' => 'URL copied',
			'media_hash_copied' => 'Hash copied',
			'media_download_success' => 'Saved to gallery',
			_ => null,
		} ?? switch (path) {
			'media_download_failed' => 'Download failed',
			'media_encryption_failed' => 'Failed to sign request',
			'media_meta_type' => 'Type',
			'media_meta_hash' => 'Hash',
			'media_meta_date' => 'Date',
			'media_meta_size' => 'Size',
			'media_servers_section' => 'Blossom servers',
			'media_servers_my_list' => 'My servers',
			'media_servers_main' => 'Main server',
			'media_servers_add_hint' => 'Server URL (https://...)',
			'media_servers_select' => 'Select',
			'media_servers_none' => 'No Blossom servers added yet',
			'settings_section_account' => 'Account',
			'settings_section_appearance' => 'Appearance',
			'settings_section_preferences' => 'Preferences',
			'settings_section_danger' => 'Danger zone',
			'settings_public_key' => 'Public key (npub)',
			'settings_secret_key' => 'Secret key (nsec)',
			'settings_secret_key_reveal' => 'Reveal',
			'settings_secret_key_hide' => 'Hide',
			'settings_secret_key_copied' => 'Secret key copied',
			'settings_secret_key_warning' => 'Never share your secret key. Anyone with it can take full control of your account.',
			'settings_public_key_copied' => 'Public key copied',
			'settings_using_external_signer' => 'Using external signer',
			'settings_theme_label' => 'Theme',
			'settings_theme_graphite' => 'Graphite',
			'settings_theme_noir' => 'Noir',
			'settings_theme_neige' => 'Neige',
			'settings_theme_ivory' => 'Ivory',
			'settings_text_size_label' => 'Text size',
			'settings_language_label' => 'Language',
			'settings_pref_gossip' => 'Gossip protocol',
			'settings_pref_gossip_desc' => 'Connect to relays where your contacts post, for a richer feed.',
			'settings_pref_link_preview' => 'Link previews',
			'settings_pref_image_preview' => 'Image previews',
			'settings_pref_video_preview' => 'Video previews',
			'settings_section_keys' => 'Keys',
			'settings_plan_period' => '/ month',
			'settings_subscription_coming_soon' => 'Subscription management coming soon.',
			'sub_current_plan' => 'Current plan',
			'sub_current' => 'Current plan',
			'sub_trial_active' => ({required Object date}) => 'Trial active — ends ${date}',
			'sub_ending_on' => ({required Object date}) => 'Subscription ending on ${date} — will revert to Free',
			'sub_next_renewal' => 'Next renewal',
			'sub_payment_method' => 'Payment method',
			'sub_last_payment' => 'Last payment',
			'sub_upgrade_now' => 'Upgrade now',
			'sub_subscribe' => 'Subscribe',
			'sub_manage' => 'Manage subscription',
			'sub_manage_subscription' => 'Manage subscription',
			'sub_manage_billing' => 'Manage billing',
			'sub_cancel' => 'Cancel subscription',
			'sub_cancel_note' => 'Cancelling will keep your access until the end of the current billing period.',
			'sub_cancel_title' => 'Cancel subscription?',
			'sub_cancel_desc' => ({required Object date}) => 'Your subscription will end on ${date}. You\'ll keep full access until then.',
			'sub_cancel_confirm' => 'Yes, cancel',
			'sub_cancel_success' => 'Subscription will end at the current period.',
			'sub_resume' => 'Resume subscription',
			'sub_resume_desc' => ({required Object date}) => 'Your subscription ends on ${date}. Resume to keep access after that date.',
			'sub_resume_success' => 'Subscription resumed successfully.',
			'sub_keep' => 'Keep subscription',
			'sub_action_failed' => 'Action failed. Please try again.',
			'sub_pending_change' => 'Pending plan change',
			'sub_change_label' => 'Change',
			'sub_takes_effect' => 'Takes effect on',
			'sub_scheduled_on' => 'Scheduled on',
			'sub_cancel_change' => 'Cancel this change',
			'sub_cancel_change_success' => 'Pending plan change cancelled.',
			'sub_change_success' => 'Plan change scheduled for next cycle.',
			'sub_manage_plans' => 'Manage plans',
			'sub_switch' => 'Switch',
			'sub_switch_title' => ({required Object plan}) => 'Switch to ${plan}?',
			'sub_switch_desc' => ({required Object price, required Object date, required Object current}) => 'You\'ll pay ${price} from ${date}. You keep ${current} until then.',
			'sub_switch_desc_no_date' => ({required Object price, required Object current}) => 'You\'ll pay ${price} from your next renewal. You keep ${current} until then.',
			'sub_switch_confirm' => 'Yes, switch',
			'pricing_plans_load_error' => 'We couldn\'t load the plans',
			'pricing_plans_load_hint' => 'Check your connection and try again.',
			'pricing_store_price_later' => 'The store will show the price before you pay.',
			'sub_note_lightning' => 'You can upgrade your plan or switch payment methods once your current billing cycle ends.',
			'sub_note_stripe' => 'Changing your payment method requires a cancellation of your current subscription, then simply resubscribe once your current billing cycle ends.',
			'sub_payment_history' => 'Payment history',
			'sub_no_payments' => 'No payments recorded yet',
			'sub_load_error' => 'Failed to load subscription data. Please try again.',
			'sub_retry' => 'Retry',
			'sub_billing_details' => 'Billing details',
			'sub_actions' => 'Actions',
			'sub_plan_label' => 'Plan',
			'sub_status_label' => 'Status',
			'sub_status_active' => 'Active',
			'sub_status_trial' => 'Trial',
			'sub_status_cancelling' => 'Cancelling',
			'sub_status_inactive' => 'Inactive',
			'subscription' => 'Subscription & Usage',
			'sub_subscription_tab' => 'Subscription',
			'sub_usage_tab' => 'Usage',
			'sub_usage_unlimited' => 'Unlimited',
			'sub_usage_locked' => 'Locked',
			'sub_usage_upgrade_prompt' => 'Upgrade to unlock this feature',
			'sub_usage_resets_in' => ({required Object time}) => 'Resets in ${time}',
			'sub_usage_resets_soon' => 'Resets soon',
			'sub_usage_load_error' => 'Could not load usage data',
			'usage_quota_exceeded' => 'Quota exceeded',
			'usage_quota_exceeded_renews' => ({required Object time}) => 'Quota exceeded — renews in ${time}',
			'usage_renews_days' => ({required Object count}) => '${count} days',
			'usage_renews_hours' => ({required Object count}) => '${count} hours',
			'usage_renews_soon' => 'moments',
			'usage_limit_reached_short' => 'Storage full',
			'usage_upgrade' => 'Upgrade',
			'settings_logout' => 'Log out',
			'settings_logout_confirm_title' => 'Log out?',
			'settings_logout_confirm_desc' => 'Your keys will be removed from this device.',
			'settings_payment_method_lightning' => 'Lightning',
			'settings_payment_method_card' => 'Card',
			'settings_payment_method_points' => 'Points',
			'analytics_no_data' => 'No data yet',
			'analytics_no_data_period' => 'No data for this period',
			'analytics_top_content' => 'Top Content',
			'analytics_no_content' => 'No content yet',
			'analytics_stat_followers' => 'Followers',
			'analytics_stat_following' => 'Following',
			'analytics_stat_notes' => 'Notes',
			'analytics_stat_articles' => 'Articles',
			'analytics_stat_reactions' => 'Reactions',
			'analytics_stat_reposts' => 'Reposts',
			'analytics_stat_zaps' => 'Zaps',
			'analytics_stat_sats_earned' => 'Sats earned',
			'analytics_chart_sats' => 'Sats Earned',
			'analytics_chart_sats_label' => 'Sats',
			'analytics_syncing' => 'Syncing',
			'analytics_reload_all' => 'Reload all data',
			'analytics_chart_engagement' => 'Engagement',
			'analytics_chart_engagement_label' => 'Reactions',
			'analytics_chart_followers' => 'Follower Growth',
			'analytics_chart_followers_label' => 'Followers',
			'analytics_chart_publishing' => 'Publishing Frequency',
			'analytics_chart_publishing_label' => 'Notes',
			'analytics_col_rank' => '#',
			'analytics_col_content' => 'Content',
			'analytics_col_kind' => 'Kind',
			'analytics_col_date' => 'Date',
			'analytics_col_sats' => 'Sats',
			'analytics_col_reactions' => 'Reactions',
			'analytics_col_reposts' => 'Reposts',
			'analytics_col_zaps' => 'Zaps',
			'analytics_kind_note' => 'Note',
			'analytics_kind_article' => 'Article',
			'analytics_kind_draft' => 'Draft',
			'analytics_no_content_text' => '(no content)',
			'analytics_time_just_now' => 'just now',
			'analytics_followers_list_btn' => 'Followers list',
			'analytics_followers_list_title' => 'Followers',
			'analytics_followers_list_empty' => 'No followers to show yet',
			'analytics_followers_on' => ({required Object date}) => 'Followers on ${date}',
			'analytics_content_on' => ({required Object date}) => 'Activity on ${date}',
			'analytics_drilldown_upsell_title' => 'Content Drill-Down',
			'analytics_drilldown_upsell_description' => 'Click-through bar analysis lets you see exactly which notes and articles drove your stats on any given day. This in-depth view is available on the Premium plan.',
			'analytics_drilldown_feature_1' => 'Per-day content breakdown',
			'analytics_drilldown_feature_2' => 'Click any chart bar to inspect posts',
			'analytics_drilldown_feature_3' => 'See zaps and reactions per note/article',
			'analytics_drilldown_feature_4' => 'Identify your best-performing content',
			'analytics_history_upsell_title' => 'Extended Analytics History',
			'analytics_history_upsell_description' => 'Viewing analytics beyond 3 months requires the Premium plan. Unlock up to 3 years of historical data to understand long-term trends in your content performance.',
			'analytics_history_feature_1' => 'Analytics history up to 3 years',
			'analytics_history_feature_2' => 'All time-range filters (6m, 1y, 2y, 3y)',
			'analytics_history_feature_3' => 'Long-term follower growth trends',
			'analytics_history_feature_4' => 'Historical zaps and engagement data',
			'pricing_toggle_usd' => '\$ USD',
			'pricing_toggle_sats' => '⚡ Sats',
			'pricing_sats_period' => 'sats / month',
			'pricing_approx_usd' => ({required Object price}) => '≈ ${price} / month',
			'pricing_approx_sats' => ({required Object sats}) => '≈ ${sats} sats / month',
			'pricing_approx_sats_discount' => ({required Object sats}) => '≈ ${sats} sats / month · 10% off with ⚡',
			'pricing_plan_label' => ({required Object plan}) => '${plan} plan',
			'pricing_welcome_back' => 'WELCOME BACK,',
			'pricing_headline_1' => 'You\'re one plan away from',
			'pricing_headline_2' => 'owning your creative future.',
			'pricing_body' => 'Your keys, your content, your revenue. Join thousands of creators publishing on Nostr — censorship-resistant, Lightning-native, and fully yours.',
			'pricing_pill_no_commission' => 'No commission on earnings',
			'pricing_pill_cancel' => 'Cancel anytime',
			'pricing_pill_pay' => 'Pay in sats or fiat',
			'pricing_pill_sovereign' => 'Self-sovereign identity',
			'pricing_trial_ended_title' => 'Your trial has ended',
			'pricing_trial_ended_body' => 'Choose a plan to continue. Your content, keys and subscribers are safe.',
			'pricing_change_user' => 'Change user',
			'pricing_ln_discount_off' => 'Pay with Bitcoin Lightning and get 10% off any plan.',
			'pricing_ln_discount_on' => 'Sats prices already include a 10% Lightning discount.',
			'pricing_most_popular' => 'Most popular',
			'pricing_cta_subscribe' => 'Subscribe',
			'pricing_footer' => 'Cancel anytime. Billed monthly.',
			'legal' => 'Legal',
			'termsOfUse' => 'Terms of Use',
			'privacyPolicy' => 'Privacy Policy',
			'settings_section_about' => 'About',
			'whatsNew' => 'What\'s New',
			'whatsNew_intro' => 'Everything new in Yaki Pro, newest first.',
			'pricing_pay_lightning' => 'Pay with Lightning',
			'pricing_waiting' => 'Waiting for payment…',
			'pricing_cancel' => 'Cancel',
			'invoice_label' => 'Lightning Invoice',
			'invoice_invalid' => 'Invalid invoice',
			'invoice_copied' => 'Invoice copied',
			'pricing_invoice_copied' => 'Invoice copied!',
			'pricing_payment_confirmed' => 'Payment confirmed!',
			'pricing_plan_activated' => ({required Object plan}) => '${plan} plan activated',
			'pricing_renews' => ({required Object date}) => '· renews ${date}',
			'pricing_refreshing' => 'Refreshing your session…',
			'pricing_invoice_session_expired' => 'The account changed. Close this invoice and start again with the intended account.',
			'pricing_invoice_update' => 'A payment update was received for this account. Check your subscription status; this does not confirm this invoice.',
			'pricing_connection_lost' => 'Connection lost. Please refresh if payment was sent.',
			'pricing_restore_purchases' => 'Restore purchases',
			'pricing_restore_nothing' => 'Nothing to restore',
			'pricing_restore_other_account' => 'This purchase is already linked to another account. Sign in with that account to use it.',
			'pricing_restore_already_active' => 'Your subscription is already active.',
			'pricing_error_iap_already_active' => 'You already have an active subscription on this plan.',
			'pricing_error_iap_manage_in_other_app' => 'Your subscription was purchased in another app. Change or cancel it there first.',
			'pricing_manage_on_store' => 'Manage subscription',
			'desktop_file_export_unavailable' => 'File export is not available on desktop yet.',
			'desktop_media_files_unavailable' => 'Media and attachments are not available on desktop yet.',
			'desktop_payments_unavailable' => 'Purchases and Stripe payout setup are unavailable on desktop.',
			'pricing_web_managed' => 'You have an active subscription managed at yakihonne.pro. Visit there to change or cancel your plan.',
			'sub_managed_via_web' => 'Your subscription is active.',
			'pricing_error_checkout' => 'Failed to get checkout link. Please try again.',
			'pricing_error_validation' => 'We couldn\'t confirm your purchase. If you were charged, use Restore purchases or contact support.',
			'pricing_iap_switching_plan' => 'Confirming your new plan with the store. This can take a moment — no need to buy again.',
			'pricing_error_server_down' => 'We can\'t reach our server, so we can\'t start your plan right now. You have not been charged. Please try again later.',
			'pricing_error_store' => 'The store couldn\'t complete the purchase. You have not been charged.',
			'pricing_error_product_unavailable' => 'This plan isn\'t available from the store right now. Please try again later.',
			'pricing_error_restore_failed' => 'Couldn\'t restore purchases. Please check your connection and try again.',
			'pricing_error_stripe_active' => 'You already have an active web subscription. Manage or cancel it from Settings before subscribing here to avoid being charged twice.',
			'pricing_error_other_active' => 'You already have an active subscription. Manage or cancel it from Settings before paying here to avoid being charged twice.',
			'pricing_error_ln_not_configured' => 'Lightning payments are not configured.',
			'pricing_error_ln_fetch' => 'Failed to fetch Lightning address.',
			'pricing_error_ln_invalid' => 'Invalid Lightning address response.',
			'pricing_error_ln_invoice' => 'Failed to generate Lightning invoice.',
			'checkout_title' => 'Checkout',
			'checkout_processing' => 'Completing your purchase…',
			'checkout_processing_hint' => 'Keep this screen open — this usually takes a few seconds.',
			'checkout_order_summary' => 'Order summary',
			'checkout_plan' => 'Plan',
			'checkout_total' => 'Total',
			'checkout_method' => 'Payment method',
			'checkout_method_iap' => 'In-app purchase',
			'checkout_method_stripe' => 'Card',
			'checkout_method_ln' => 'Bitcoin Lightning',
			'checkout_failed' => 'Payment couldn\'t be completed',
			'checkout_retry' => 'Try again',
			'checkout_wait_title' => 'Payment not confirmed yet',
			'checkout_wait_store' => 'The store hasn\'t confirmed this payment yet. If you paid, your plan starts as soon as the confirmation arrives. You can close this screen.',
			'checkout_wait_pending' => 'Your payment is pending. Your plan starts once the store confirms it, so there is no need to buy again. You can close this screen.',
			'checkout_wait_server' => 'The store has your payment, but we couldn\'t confirm your plan yet. We keep checking, so please don\'t buy again. You can close this screen.',
			'checkout_check_again' => 'Check again',
			'pricing_restore_check_failed' => 'We couldn\'t check your purchases, so we don\'t know yet if there is something to restore. Check your connection and try again.',
			'pricing_restore_pending' => 'Your payment is still pending. Your plan starts once the store confirms it.',
			'checkout_stripe_opened' => 'We opened checkout in your browser. Come back once you\'re done — your plan activates automatically.',
			'checkout_setup_identity' => 'Set up your identity',
			'checkout_skip' => 'Skip for now',
			'onboarding_title' => 'Choose your name',
			'onboarding_eyebrow' => 'Welcome aboard',
			'onboarding_heading' => 'Claim your name',
			'onboarding_desc' => 'Pick one name and we\'ll set up your profile link, your NIP-05 address and your Lightning address at once.',
			'onboarding_name_label' => 'Username',
			'onboarding_name_hint' => 'yourname',
			'onboarding_nostr_address' => 'NIP-05 address',
			'onboarding_lightning_address' => 'Lightning address',
			'onboarding_lightning_desc' => 'Optional — leave empty to skip creating a wallet.',
			'onboarding_username_rules' => 'Usernames are lowercase, 3–30 characters, letters, numbers, _ and - only. They cannot be changed once set.',
			'onboarding_username_invalid' => 'Use 3–30 lowercase letters, numbers, _ or - only.',
			'onboarding_claim' => 'Claim my name',
			'onboarding_done_title' => 'You\'re all set',
			'onboarding_done_desc' => 'Your identity is ready across Yakihonne.',
			'onboarding_done_cta' => 'Continue',
			'onboarding_wallet_backup' => 'Wallet connection',
			'onboarding_wallet_backup_desc' => 'Back up this connection string to use your wallet elsewhere. Anyone who has it can spend your funds.',
			'onboarding_wallet_backup_failed' => 'Could not save the file',
			'onboarding_maybe_later' => 'Maybe later',
			'onboarding_override_nip05' => 'Replace the NIP-05 address on my Nostr profile',
			'onboarding_override_lud16' => 'Replace the Lightning address on my Nostr profile',
			'onboarding_override_both' => 'Replace the NIP-05 and Lightning addresses on my Nostr profile',
			'onboarding_override_desc' => ({required Object current}) => 'Your profile currently uses ${current}. Unchecking keeps your profile as it is — the name is still claimed on your account.',
			'onboarding_wallet_taken' => 'That name is already taken for a wallet. Try another one.',
			'onboarding_claim_failed' => 'That didn\'t go through. Try again.',
			'onboarding_wallet_uncertain' => 'The wallet may already have been created, so it can\'t be tried again here. Clear the Lightning address to continue without it.',
			'onboarding_wallet_unreadable' => 'The wallet was set up but the response couldn\'t be read. Try again.',
			'onboarding_validate' => 'Validate',
			'onboarding_status_available' => 'Available',
			'onboarding_status_taken' => 'Taken',
			'onboarding_status_already_set' => 'Already yours',
			'onboarding_start' => 'Start',
			'pricing_plan_creator_name' => 'Creator',
			'pricing_plan_creator_price' => '\$11.99',
			'pricing_plan_creator_sats' => '18,000',
			'pricing_plan_creator_cta' => 'Get Creator',
			'pricing_plan_creator_desc' => 'For writers who want to publish, monetize, and understand their audience.',
			'pricing_plan_pro_name' => 'Premium',
			'pricing_plan_pro_price' => '\$22.99',
			'pricing_plan_pro_sats' => '38,000',
			'pricing_plan_pro_cta' => 'Get Premium',
			'pricing_current_plan' => 'Current Plan',
			'pricing_upgrade_to_premium' => 'Upgrade to Premium',
			'pricing_plan_pro_desc' => 'For serious creators who want AI in their corner and the full analytics picture.',
			'pricing_feature_unlimited_publishing' => 'Unlimited articles & notes publishing',
			'pricing_feature_nostr_identity' => 'Nostr-native identity (npub / nsec)',
			'pricing_feature_content_gating' => 'Premium content gating (NIP-63)',
			'pricing_feature_subscriber_mgmt' => 'Subscriber management',
			'pricing_feature_ln_paywall' => 'Lightning paywall — no commission',
			'pricing_feature_analytics_3m' => 'Creator Analytics — up to 3 months',
			'pricing_feature_storage_50' => '50 GB Blossom media storage',
			'pricing_feature_ai_writing' => 'AI Writing Assistant',
			'pricing_feature_second_reader' => 'Second Reader AI (5 personas)',
			'pricing_feature_energy_mapper' => 'Energy Mapper',
			'pricing_feature_everything_creator' => 'Everything in Creator',
			'pricing_feature_ai_writing_unlimited' => 'AI Writing Assistant — unlimited',
			'pricing_feature_second_reader_all' => 'Second Reader AI (all 5 personas)',
			'pricing_feature_energy_mapper_full' => 'Energy Mapper — per-sentence emotion graph',
			'pricing_feature_diff_viewer' => 'Inline diff viewer — accept / reject changes',
			'pricing_feature_analytics_3y' => 'Analytics — up to 3 years of history',
			'pricing_feature_bar_drilldown' => 'Click-through bar drill-down per note/article',
			'pricing_feature_storage_100' => '100 GB Blossom media storage',
			'pricing_feature_early_access' => 'Early access to new features',
			'note_desktop_write_something' => 'Write something...',
			'note_desktop_paid_note' => 'Paid note',
			'note_editor_placeholder' => 'What\'s on your mind?',
			'note_editor_publish' => 'Publish',
			'note_editor_preview' => 'Preview',
			'note_editor_write' => 'Write',
			'note_editor_characters' => ({required Object count}) => '${count} characters',
			'note_editor_publish_success' => 'Note published',
			'note_editor_schedule_success' => 'Note scheduled',
			'note_editor_publish_error' => 'Failed to publish note',
			'note_editor_empty_error' => 'Write something first',
			'note_editor_draft_restored' => 'Draft restored',
			'note_editor_gif' => 'GIF',
			'note_editor_emoji' => 'Emoji',
			'note_editor_media' => 'Media',
			'note_editor_schedule' => 'Schedule',
			'note_editor_no_relays' => 'No relays configured. Set your outbox relays first.',
			'note_editor_no_premium_relays' => 'None of your relays support premium content (NIP-63). Set up a relay in the Subscribers view first.',
			'note_editor_error_generating' => 'Error generating event',
			'note_editor_error_sending' => 'Failed to send note',
			'premium_gate_setup_title' => 'Premium isn\'t ready yet',
			'premium_gate_setup_desc' => 'Finish the setup below before publishing premium content.',
			'premium_gate_gap_plans_title' => 'No subscription plan',
			'premium_gate_gap_plans_desc' => 'Enable a payment provider and add at least one pricing tier so subscribers have something to buy.',
			'premium_gate_gap_relays_title' => 'No premium relay',
			'premium_gate_gap_relays_desc' => 'Your relay list has no NIP-63 relay, so premium content has nowhere to be published.',
			'premium_gate_setup_action' => 'Set up plans',
			'note_editor_premium_content' => 'Premium content',
			'note_editor_energy_mapper' => 'Energy mapper',
			'article_editor_title_placeholder' => 'Give me a catchy title',
			'article_editor_body_placeholder' => 'What\'s on your mind?',
			'article_editor_next' => 'Next',
			'article_editor_save_draft' => 'Save draft',
			'article_editor_delete_draft' => 'Delete draft',
			'article_editor_draft_saved' => 'Draft saved',
			'article_editor_draft_deleted' => 'Draft deleted',
			'article_editor_draft_restored' => 'Draft restored — you can keep writing',
			'article_editor_publish_success' => 'Article published',
			'article_editor_draft_success' => 'Draft saved to relays',
			'article_editor_publish_error' => 'Failed to publish article',
			'article_editor_empty_title' => 'Title is required',
			'article_editor_empty_content' => 'Content is required',
			'article_editor_new' => 'New article',
			'write_picker_title' => 'Create',
			'write_picker_note_title' => 'Note',
			'write_picker_note_subtitle' => 'Short-form text',
			'write_picker_article_title' => 'Article',
			'write_picker_article_subtitle' => 'Long-form content with rich formatting',
			'article_editor_edit' => 'Edit article',
			'article_editor_add_cover' => 'Add cover image',
			'article_editor_empty_error' => 'Title and content are required',
			'article_editor_error_generating' => 'Error generating event',
			'send_unconfirmed' => 'We couldn\'t confirm it was sent. Your text is saved. Check before trying again.',
			'send_offline' => 'No internet connection. Your text is saved. Check before trying again.',
			'article_editor_published' => 'Article published',
			'article_editor_math' => 'Math equation',
			'article_editor_math_preview' => 'Preview',
			'article_editor_math_invalid' => 'Invalid equation',
			'article_editor_math_add' => 'Add',
			'article_editor_math_save' => 'Save',
			'article_editor_tag_user' => 'Tag user',
			'article_editor_tag_user_search' => 'Search users…',
			'article_editor_table' => 'Table',
			'article_editor_table_header' => 'Title',
			'article_editor_table_rows' => 'Rows',
			'article_editor_table_columns' => 'Columns',
			'article_editor_table_add' => 'Add',
			'article_editor_table_save' => 'Save',
			'article_editor_table_delete' => 'Delete',
			'article_editor_separator' => 'Separator',
			'article_editor_image' => 'Image',
			'article_editor_export_pdf' => 'Export as PDF',
			'article_editor_export_error' => 'Failed to export PDF',
			'publish_modal_title' => 'Publish article',
			'publish_modal_cover' => 'Cover image',
			'publish_modal_cover_upload' => 'Upload cover',
			'publish_modal_cover_change' => 'Change',
			'publish_modal_cover_remove' => 'Remove',
			'publish_modal_summary' => 'Summary',
			'publish_modal_summary_placeholder' => 'Short description of your article…',
			'publish_modal_tags' => 'Tags',
			'publish_modal_tags_placeholder' => 'Add a tag…',
			'publish_modal_tag_add' => 'Add',
			'publish_modal_sensitive' => 'Content warning',
			'publish_modal_sensitive_desc' => 'Mark this article as sensitive content',
			'publish_modal_zap_splits' => 'Zap splits',
			'publish_modal_zap_splits_desc' => 'Split incoming zaps with collaborators',
			'publish_modal_zap_add' => 'Add collaborator',
			'publish_modal_zap_remove' => 'Remove',
			'publish_modal_publish' => 'Publish',
			'publish_modal_save_draft' => 'Save as draft',
			'publish_modal_word_count' => ({required Object count}) => '${count} words',
			'publish_modal_read_time' => ({required Object minutes}) => '${minutes} min read',
			'publish_modal_delete_old_draft' => 'Delete old draft after publishing',
			'energy_mapper_title' => 'Energy Map',
			'energy_mapper_analyze' => 'Energy Mapper',
			'energy_mapper_loading' => 'Analyzing energy…',
			'energy_mapper_error' => 'Failed to analyze note',
			'energy_mapper_empty' => 'Write a note first to analyze its energy',
			'energy_mapper_sentence' => ({required Object index}) => 'S${index}',
			'energy_mapper_energy_label' => 'Energy',
			'energy_mapper_reason' => 'Why',
			'energy_mapper_close' => 'Close',
			'energy_mapper_tap_hint' => 'Tap a chip or dot to inspect a sentence',
			'energy_mapper_label_low' => 'Low energy',
			'energy_mapper_label_medium' => 'Medium energy',
			'energy_mapper_label_high' => 'High energy',
			'energy_mapper_premium_required' => 'Energy Mapper is a Premium feature',
			'energy_upsell_badge' => 'Premium Plan',
			'energy_upsell_title' => 'AI Writing Tools',
			'energy_upsell_description' => 'The AI Writing Assistant, Second Reader personas, and Energy Mapper are exclusive to the Premium plan. Get AI-powered feedback, per-paragraph analysis, and emotional pacing insights.',
			'energy_upsell_upgrade' => 'Upgrade to Premium',
			'energy_upsell_maybe_later' => 'Maybe later',
			'second_reader_title' => 'Second Reader',
			'second_reader_choose' => 'Choose your Second Reader',
			'second_reader_loading' => 'Reading your article…',
			'second_reader_analyzing' => 'Analyzing paragraph…',
			'second_reader_no_reactions' => 'Your reader has no notes yet. Keep writing.',
			'second_reader_fix_with_ai' => 'Fix with AI',
			'second_reader_improve_with_ai' => 'Improve with AI',
			'second_reader_ignore' => 'Ignore',
			'second_reader_clear' => 'Clear',
			'second_reader_switch' => 'Switch',
			'second_reader_resolved' => ({required Object count}) => '${count} resolved',
			'second_reader_min_words' => 'Write at least 50 words before analyzing',
			'second_reader_error' => 'Failed to analyze article',
			'second_reader_premium_required' => 'Second Reader is a Premium feature',
			'second_reader_paragraph' => ({required Object index}) => '¶${index}',
			'second_reader_last_used' => 'Last used',
			'second_reader_fixed_with_ai' => 'Fixed with AI',
			'second_reader_marked_read' => 'Marked as read',
			'ask_ai_title' => 'Ask YakiAI',
			'ask_ai_placeholder' => 'Ask anything…',
			'ask_ai_send' => 'Send',
			'ask_ai_clear' => 'Clear',
			'ask_ai_empty_hint' => 'Ask me to improve your article, rewrite a section, add an introduction, adjust tone, or anything else.',
			'ask_ai_stale_editor' => 'The article changed since this suggestion was requested. Ask AI again to review the latest version.',
			'ask_ai_error' => 'Failed to get AI response',
			'ask_ai_loading' => 'Thinking…',
			'ask_ai_premium_required' => 'Ask AI is a Premium feature',
			'ask_ai_prefill_fix' => ({required Object index, required Object comment}) => 'Fix paragraph ${index}: ${comment}',
			'ask_ai_review_changes' => ({required Object count}) => 'Review changes (${count})',
			'ask_ai_apply' => 'Apply',
			'ask_ai_changes_applied' => 'Changes applied',
			'ask_ai_back' => 'Back',
			'diff_viewer_title' => 'AI Suggestions',
			'diff_viewer_accept_all' => 'Accept all',
			'diff_viewer_reject_all' => 'Reject all',
			'diff_viewer_accept' => 'Accept',
			'diff_viewer_reject' => 'Reject',
			'diff_viewer_accepted' => 'Accepted',
			'diff_viewer_rejected' => 'Rejected',
			'diff_viewer_applying' => 'Applying changes…',
			'giphy_gifs' => 'GIFs',
			'giphy_stickers' => 'Stickers',
			'giphy_search_placeholder' => 'Search…',
			'giphy_empty' => 'No results',
			'giphy_loading_error' => 'Failed to load GIFs',
			'no_title' => 'No title',
			'no_description' => 'No description',
			'read_time' => ({required Object time}) => '${time}m read',
			'articles_num' => ({required Object number}) => '${number} article(s)',
			'videos_num' => ({required Object number}) => '${number} video(s)',
			'watch_now' => 'watch now',
			'public_key_copied' => 'Public key was copied! 👏',
			'curation' => 'Curation',
			'curation_items_num' => ({required Object number}) => '${number} item(s)',
			'posted_from' => 'Posted from',
			'posted_by' => 'Posted by',
			'edit' => 'Edit',
			'editProfile' => 'Edit profile',
			'updateProfile' => 'Update profile',
			'userName' => 'Username',
			'yourName' => 'Your name',
			'displayName' => 'Display name',
			'yourDisplayName' => 'Your display name',
			'aboutYou' => 'About you',
			'writeSomethingAboutYou' => 'Write something about you',
			'website' => 'Website',
			'yourWebsite' => 'Your website',
			'verifyNip05' => 'NIP-05',
			'enterNip05' => 'Enter your NIP-05',
			'lightningAddress' => 'Lightning address',
			'enterLn' => 'Enter your lightning address',
			'pictureUrl' => 'Picture url',
			'enterPictureUrl' => 'Enter picture url',
			'coverUrl' => 'Cover url',
			'enterCoverUrl' => 'Enter cover url',
			'more' => 'More',
			'less' => 'Less',
			'active' => 'Active',
			'addCover' => 'Add cover',
			'editCover' => 'Edit cover',
			_ => null,
		} ?? switch (path) {
			'addPicture' => 'Add picture',
			'editPicture' => 'Edit picture',
			'deleteCoverPic' => 'Delete cover picture',
			'deleteCoverPicDesc' => 'Are you sure you want to delete your cover picture?',
			'updatedSuccesfuly' => 'Updated successfully',
			'errorUpdatingData' => 'Error updating data',
			'submitValidLud' => 'Submit a valid lightning address',
			'textSuccesfulyCopied' => 'Text was copied successfully',
			'yakiUsername' => 'Yaki username',
			'yakiNip05' => 'Yaki NIP-05',
			'yakiNip05AlreadySet' => 'This address is already set on your Nostr profile.',
			'yakiNip05ChangeName' => 'Change name',
			'yakiNip05ReplaceWarning' => 'Claiming a new name replaces the one you own.',
			'yakiNip05ClaimAndUse' => 'Claim & use',
			'yakiNip05Revert' => 'Revert changes',
			'linkWallet' => 'Link wallet',
			'addWallet' => 'Add wallet',
			'createWallet' => 'Create wallet',
			'noWalletsLinked' => 'No wallet linked yet.',
			'wallets' => 'Wallets',
			'walletLinked' => 'Lightning address updated on your profile',
			'walletDeleted' => 'Wallet removed from this device',
			'walletNotSaved' => 'The wallet was created but could not be saved on this device. Back up its connection now.',
			'copyLightningAddress' => 'Copy lightning address',
			'copyNwc' => 'Copy connection string',
			'deleteWallet' => 'Delete wallet',
			'manage' => 'Manage',
			'exportAllWallets' => 'Export all wallets',
			'deleteWalletLocalOnly' => 'This only removes it from this device. The connection string cannot be issued again, so export it first.',
			'desktopAccountSettings' => 'Account and settings',
			'desktopWriteArticle' => 'Write article',
			'desktopWritingGuide' => 'Writing guide',
			'desktopGuideIntro' => 'Start with a clear title, then develop one idea at a time.',
			'desktopGuideDrafts' => 'Account drafts belong to the selected account.',
			'desktopGuidePlanning' => 'Planning an article',
			'desktopGuidePlanningBody' => 'Choose a reader, a main point, and supporting details.',
			'desktopGuideExample' => 'Example outline',
			'desktopGuideOutline' => 'Introduction · Details · Conclusion',
			'desktopGuideViewExample' => 'View example outline',
			'desktopContentMayBeIncomplete' => 'Results may be incomplete. Refresh to check again.',
			'desktopRelayAccepted' => 'A relay accepted the request. Final delivery is not confirmed; check the destination before retrying.',
			'desktopSendUnconfirmed' => 'Could not confirm the send. The draft was not cleared. Check the destination before trying again.',
			'desktopContentLoadError' => 'Could not load content.',
			'desktopCloseMenu' => 'Close workspace menu',
			'desktopOpenMenu' => 'Open workspace menu',
			'desktopWorkspace' => 'Workspace',
			'desktopCloseGuide' => 'Close writing guide',
			'desktopOpenGuide' => 'Open writing guide',
			'desktopResizePanes' => 'Resize panes',
			'desktopPixels' => ({required Object count}) => '${count} pixels',
			'desktopRefreshContent' => 'Refresh content',
			'addZapGoal' => 'Add a zap goal',
			'zapGoalLabel' => 'Zap goal',
			'zapGoalHelp' => 'Set a target in sats and let people fund it with zaps.',
			'zapGoalAmount' => 'Goal amount',
			'zapGoalDescription' => 'What is this goal for?',
			'zapGoalEndDate' => 'Add an end date (optional)',
			'zapGoalUpgrade' => 'Upgrade to Basic or Premium to set a goal above 1,000,000 sats.',
			'zapGoalWalletRequired' => 'Add a Lightning address that supports Nostr zaps to create a goal.',
			'invalidZapGoal' => 'Enter a positive amount, a description, and a future end date if needed.',
			'replaceZapGoal' => 'Replace',
			'keepZapGoal' => 'Keep goal',
			'zapGoalWillRemove' => 'This goal will be removed when you publish. The sats you already received stay in your wallet.',
			'zapGoalWillReplace' => 'The new goal will replace this one when you publish.',
			'zapGoalReached' => 'Goal reached',
			'zapGoalUnverified' => 'Progress can’t be verified',
			'zapGoalEnds' => ({required Object date}) => 'Ends on ${date}',
			'zapGoalTally' => ({required Object received, required Object target}) => '${received} of ${target} sats',
			'contributeZapGoal' => 'Contribute',
			'sats' => 'sats',
			'zappers' => 'Zappers',
			'clearDate' => 'Clear date',
			'relaysNotReached' => 'Could not reach relays',
			'storage_failure_title' => 'We can’t open your account',
			'storage_failure_body' => 'YakiPro couldn’t read the key saved on this phone. This can be temporary, and nothing has been deleted.',
			'storage_failure_hint' => 'Unlock your phone, then try again.',
			'storage_failure_still' => 'Still can’t open it. Restart your phone, then try again.',
			'storage_failure_not_removed' => 'The account couldn’t be removed. Restart your phone, then try again.',
			'storage_failure_retry' => 'Try again',
			'storage_failure_remove' => 'Remove account',
			'storage_failure_confirm_title' => 'Remove account from this phone?',
			'storage_failure_confirm_desc' => 'Your saved key and wallet connections will be deleted from this phone. This can’t be undone.',
			'storage_failure_confirm_backup' => 'If you signed in with a private key and have no backup, you’ll lose access to the account for good.',
			'storage_failure_confirm_button' => 'Remove',
			'cm_public' => 'Public',
			'cm_invite_only' => 'Invite only',
			'cm_subscribers' => 'Subscribers',
			'cm_members' => ({required Object number}) => '${number} members',
			'cm_one_member' => '1 member',
			'cm_included' => 'Included with your subscription',
			'cm_included_posts' => 'Premium notes, articles and media',
			'cm_community' => 'Community',
			'cm_yours' => 'Your communities',
			'cm_tab' => 'Communities',
			'cm_new' => 'New community',
			'cm_none_title' => 'No communities yet',
			'cm_none_desc' => 'Give your subscribers a private place to talk, or open one for everyone. Members chat in YakiHonne.',
			'cm_unreachable' => ({required Object relay}) => 'Couldn’t reach ${relay}',
			'cm_changes' => ({required Object number}) => '${number} changes to sync',
			'cm_one_change' => '1 change to sync',
			'cm_banner' => ({required Object name, required Object number}) => '${name} has ${number} changes to sync',
			'cm_banner_one' => ({required Object name}) => '${name} has 1 change to sync',
			'cm_to_add' => ({required Object number}) => '${number} people to add',
			'cm_to_add_one' => '1 person to add',
			'cm_to_remove' => ({required Object number}) => '${number} to remove',
			'cm_to_refill' => ({required Object number}) => '${number} invites to refill',
			'cm_to_refill_one' => '1 invite to refill',
			'cm_later' => 'Later',
			'cm_review' => 'Review',
			'cm_included_note' => 'Every price above includes everything in this list. Subscriber pages show it under your prices.',
			'cm_included_unknown' => 'Your communities couldn’t be loaded',
			'cm_members_title' => 'Members',
			'cm_active_subscribers' => 'Active subscribers',
			'cm_waiting_to_join' => 'Waiting to join',
			'cm_invites_ready' => 'Invites ready',
			'cm_sync' => ({required Object number}) => 'Sync ${number} changes',
			'cm_sync_one' => 'Sync 1 change',
			'cm_numbers_failed' => 'The subscriber numbers couldn’t be loaded',
			'cm_paid_waiting' => 'Paid, waiting to be added',
			'cm_since' => ({required Object date}) => 'Since ${date}',
			'cm_sub_ended' => 'Subscription ended',
			'cm_ended' => ({required Object date}) => 'Ended ${date}',
			'cm_removed_on' => ({required Object date}) => 'Removed on ${date}',
			'cm_settings' => 'Settings',
			'cm_part_of_sub' => 'Part of my subscription',
			'cm_part_of_sub_desc' => 'Shown on your subscribe page. Subscribers join with one tap.',
			'cm_free_note' => 'This community is free. Turn this on to make it only for subscribers.',
			'cm_auto_sync' => 'Sync when I open YakiPro',
			'cm_auto_sync_desc' => 'You still approve each sync in your signer.',
			'cm_remove_after' => 'Remove after a subscription ends',
			'cm_remove_after_desc' => 'Premium posts stop at once either way.',
			'cm_right_away' => 'Right away',
			'cm_right_away_desc' => 'At your next sync.',
			'cm_after_days' => ({required Object number}) => 'After ${number} days',
			'cm_manage' => 'Manage community',
			'cm_open_yakihonne' => 'Open in YakiHonne',
			'cm_open_yakihonne_desc' => 'Chat with your members there',
			'cm_access' => 'Access',
			'cm_invites' => 'Invites',
			'cm_delete' => 'Delete community',
			'cm_delete_title' => ({required Object name}) => 'Delete ${name}?',
			'cm_delete_desc' => 'It disappears for everyone, with all its messages. This can’t be undone.',
			'cm_saved' => 'Changes saved',
			'cm_deleted' => 'Community deleted',
			'cm_about' => 'About',
			'cm_pictures_note' => 'Pictures are uploaded to your media server, like your profile picture.',
			'cm_image_types' => 'Choose a JPG, PNG, GIF or WebP image.',
			'cm_add_banner' => 'Add a banner',
			'cm_add_picture' => 'Add a picture',
			'cm_members_only' => 'Members only',
			'cm_members_can_post' => 'Members can post',
			'cm_polls' => 'Polls',
			'cm_events' => 'Events',
			'cm_zap_goals' => 'Zap goals',
			'cm_reactions' => 'Reactions',
			'cm_make_public_title' => 'Make it public?',
			'cm_make_public_desc' => 'Everyone will be able to read it, including older messages.',
			'cm_make_public' => 'Make public',
			'cm_invite_only_desc' => 'Anyone can read. Joining needs an invite link.',
			'cm_public_desc' => 'Anyone can read and join.',
			'cm_add_person' => 'Add someone: name or npub',
			'cm_add_title' => ({required Object name}) => 'Add ${name}?',
			'cm_add_desc' => 'They become a member right away.',
			'cm_member_added' => ({required Object name}) => '${name} is a member now',
			'cm_make_admin_title' => ({required Object name}) => 'Make ${name} an admin?',
			'cm_make_admin_desc' => 'Admins can change roles, remove people and delete the community.',
			'cm_make_admin' => 'Make admin',
			'cm_make_moderator' => 'Make moderator',
			'cm_remove_role' => 'Remove role',
			'cm_remove_member' => 'Remove from community',
			'cm_remove_member_title' => ({required Object name}) => 'Remove ${name}?',
			'cm_remove_member_desc' => 'They can’t come back with an invite. Someone who manages the community has to add them.',
			'cm_member_removed' => ({required Object name}) => '${name} was removed',
			'cm_role_changed' => 'Role changed',
			'cm_invites_public' => 'Anyone can join',
			'cm_invites_public_desc' => 'A public community doesn’t need invites. To use them, change it to invite only in Access.',
			'cm_invites_desc' => 'Each link works once. Whoever opens it can join right away.',
			'cm_new_link' => 'New invite link',
			'cm_invites_failed' => 'The invites couldn’t be loaded',
			'cm_no_invites' => 'No invite links yet',
			'cm_action_failed' => 'That didn’t work. Please try again.',
			'cm_invite_copied' => 'Invite link copied. It works once.',
			'cm_created_on' => ({required Object date}) => 'Created ${date}',
			'cm_refused' => 'The relay refused this.',
			'cm_sign_in_needed' => 'Sign in to this relay first',
			'cm_no_answer' => 'The relay didn’t answer. Please try again.',
			'cm_not_allowed' => 'You can’t do this. Your role may have changed.',
			'cm_already_member' => 'Already a member',
			'cm_admin' => 'Admin',
			'cm_moderator' => 'Moderator',
			'cm_delete_sub_desc' => 'It disappears for everyone, with all its messages. This can’t be undone. It is also taken out of your subscription.',
			'cm_info' => 'Info',
			'cm_members_only_desc' => 'Only members can read it. To change who can join, turn off “Part of my subscription”.',
			'cm_members_only_read' => 'Only members can read it.',
			'cm_access_locked' => 'To change who can join, turn off “Part of my subscription”.',
			'cm_open_settings' => 'Open settings',
			'cm_codes_ready' => ({required Object number, required Object total}) => '${number} of ${total} invites ready for subscribers',
			'cm_codes_ready_desc' => 'YakiPro gives them out when a subscriber joins. They aren’t listed here, because sharing one lets someone in without paying.',
			'cm_invite_free' => 'Invite someone for free',
			'cm_plans_unknown' => 'Your subscription couldn’t be checked, so nothing was deleted. Please try again.',
			'cm_still_in_plans' => ({required Object name}) => '${name} is deleted, but still in your subscription',
			'cm_still_in_plans_desc' => 'Your subscribe page may still show it. Try again to take it out.',
			'cm_load_failed' => 'The community couldn’t be loaded',
			'cm_actions' => ({required Object name}) => 'Actions for ${name}',
			'cm_create_title' => 'Create a community',
			'cm_step_basics' => ({required Object index, required Object total}) => 'Step ${index} of ${total}: basics',
			'cm_step_access' => ({required Object index, required Object total}) => 'Step ${index} of ${total}: access',
			'cm_step_relay' => ({required Object index, required Object total}) => 'Step ${index} of ${total}: relay',
			'cm_step_review' => ({required Object index, required Object total}) => 'Step ${index} of ${total}: review',
			'cm_subscribers_desc' => 'Only your paying subscribers can read and post. They join with their subscription.',
			'cm_needs_plans' => 'You need subscription plans first.',
			'cm_set_up_plans' => 'Set up plans',
			'cm_own_plans_failed' => 'Your plans couldn’t be loaded. Tap to try again.',
			'cm_not_in_plans' => 'Your community is made, but it isn’t in your plans yet. Tap Create community to finish.',
			'cm_relay_premium' => 'YakiHonne’s premium relay. Recommended.',
			'cm_relay_yours' => 'From one of your communities.',
			'cm_relay_can' => 'You can create here',
			'cm_relay_asks' => 'The relay answers when you create',
			'cm_relay_invite' => 'Needs an invite to this relay',
			'cm_relay_plan' => 'Needs a paid plan',
			'cm_relay_no_groups' => 'No communities on this relay',
			'cm_relay_no_subs' => 'Doesn’t work with subscriptions',
			'cm_relay_offline' => 'The relay isn’t answering',
			'cm_see_plans' => 'See plans',
			'cm_relay' => 'Relay',
			'cm_can_post_list' => 'Messages, threads, polls, events, zap goals',
			'cm_approve' => ({required Object number}) => 'Your signer will ask you to approve ${number} events. Keep the app open until it’s done.',
			'cm_approve_more' => ({required Object number}) => 'Your signer will ask you to approve ${number} more events. Keep the app open until it’s done.',
			'cm_approve_one_more' => 'Your signer will ask you to approve 1 more event. Keep the app open until it’s done.',
			'cm_keep_open' => 'Keep the app open until it’s done.',
			'cm_create' => 'Create community',
			'cm_created' => 'Your community is ready',
			'cm_create_stopped' => 'It stopped partway. Tap Create community to continue where it left off.',
			'cm_create_refused' => 'This relay doesn’t let you create a community.',
			'cm_create_not_joined' => 'We couldn’t add you to this relay, so the community wasn’t created. Please try again later.',
			'cm_sign_in_title' => ({required Object relay}) => 'Sign in to ${relay}?',
			'cm_sign_in_desc' => 'This relay asks who you are before you can create a community on it. You approve this in your signer.',
			'cm_sign_in' => 'Sign in',
			'cm_not_now' => 'Not now',
			'cm_sync_title' => ({required Object name}) => 'Sync ${name}',
			'cm_approvals' => ({required Object number}) => 'Your signer will ask you to approve ${number} events.',
			'cm_approvals_one' => 'Your signer will ask you to approve 1 event.',
			'cm_approvals_more' => ({required Object number}) => 'Your signer will ask you to approve ${number} more events.',
			'cm_approvals_one_more' => 'Your signer will ask you to approve 1 more event.',
			'cm_sync_add' => ({required Object number}) => 'Add ${number} people who paid and are waiting',
			'cm_sync_add_one' => 'Add 1 person who paid and is waiting',
			'cm_sync_remove' => ({required Object number}) => 'Remove ${number} people whose subscription ended',
			'cm_sync_remove_one' => 'Remove 1 person whose subscription ended',
			'cm_sync_codes' => ({required Object number, required Object total}) => 'Create ${number} new invites (back to ${total} ready)',
			'cm_sync_codes_one' => ({required Object total}) => 'Create 1 new invite (back to ${total} ready)',
			'cm_sync_button' => 'Sign and sync',
			'cm_signing' => 'Signing…',
			'cm_synced' => 'All synced',
			'cm_synced_added' => ({required Object number}) => 'Added: ${number}',
			'cm_synced_removed' => ({required Object number}) => 'Removed: ${number}',
			'cm_synced_codes' => ({required Object number}) => 'Invites ready: ${number}',
			'cm_up_to_date' => 'Everything is up to date.',
			'cm_done' => 'Done',
			'cm_not_signed' => 'It wasn’t signed.',
			'cm_too_slow' => 'It took too long to sign. Please try again.',
			'cm_relay_refused' => ({required Object message}) => 'The relay refused: ${message}',
			'cm_not_saved' => 'The relay accepted it, but YakiPro couldn’t save it. Try again; you won’t need to sign again.',
			'cm_other_creator' => 'Another admin already manages subscriptions for this community. Take it out of your subscription, because subscribers can’t join it.',
			'cm_now_public' => 'This community is public now, so it can’t have invites. Turn “Part of my subscription” off and on again to make it private.',
			'cm_own_plans_unknown' => 'Your subscription couldn’t be checked. Please try again.',
			'cm_plans_not_sent' => 'Your subscription is signed, but not sent yet. Try again; you won’t need to sign it again.',
			'cm_not_private' => 'The relay didn’t make it private, so it wasn’t added to your subscription.',
			'cm_sub_on_title' => ({required Object name}) => 'Make ${name} part of your subscription?',
			'cm_sub_on_desc' => 'It becomes private: only members can read and post. Current members stay, and you can remove people in Manage community. Invite links you already shared keep working until they’re used.',
			'cm_sub_on_private' => 'Make it private',
			'cm_sub_on_plans' => 'Add it to your subscription',
			'cm_sub_on_codes' => ({required Object number}) => 'Create ${number} invites',
			'cm_sub_on_codes_one' => 'Create 1 invite',
			'cm_sub_on_button' => 'Make it part of my subscription',
			'cm_sub_off_title' => ({required Object name}) => 'Take ${name} out of your subscription?',
			'cm_sub_off_desc' => 'Subscribers can no longer join with their subscription, and syncing stops. Current members stay.',
			'cm_keep_private' => 'Keep it private',
			'cm_keep_private_desc' => 'Only members can read. New people need an invite link.',
			'cm_become_public' => 'Make it public',
			'cm_sub_off_button' => 'Take it out',
			'cm_relay_no_subs_note' => 'Its relay doesn’t work with subscriptions.',
			_ => null,
		};
	}
}
