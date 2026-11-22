// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/logify_cubit/logify_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'desktop_key_paste.dart';
import 'widgets/google_login_sheet.dart';
import 'widgets/login_card.dart';
import 'widgets/login_gradient_blobs.dart';
import 'widgets/login_layouts.dart';
import 'widgets/login_mesh_background.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _keyController = TextEditingController();
  final _bunkerController = TextEditingController();

  LoginStep _step = LoginStep.options;
  bool _obscureKey = true;
  bool _loading = false;
  int _keyPasteGeneration = 0;

  // Awaited by LogifyCubit.login before it emits the key, so the app swaps
  // once — login card straight to its final screen, no splash in between.
  Future<void> _onLoginSuccess() async {
    await yakiProAuthCubit.loginToBackend();
  }

  void _handleStepChanged(LoginStep newStep) {
    _keyPasteGeneration++;
    if (_step == LoginStep.bunker && newStep == LoginStep.options) {
      context.read<LogifyCubit>().offloadRemoteSigner();
    }
    setState(() => _step = newStep);
  }

  void _keyChanged() {
    _keyPasteGeneration++;
    setState(() {});
  }

  Future<void> _loginWithKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      if (isDesktopPlatform) {
        final generation = ++_keyPasteGeneration;
        final result = await pasteDesktopLoginKey(
          controller: _keyController,
          readText: () async =>
              (await Clipboard.getData(Clipboard.kTextPlain))?.text,
          isCurrent: () =>
              mounted &&
              _step == LoginStep.key &&
              generation == _keyPasteGeneration,
        );
        if (!mounted) return;
        if (result == KeyPasteResult.pasted) setState(() {});
        if (result == KeyPasteResult.failed) {
          BotToastUtils.showError(context.t.somethingWentWrong);
        }
        return;
      }
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      if (clip?.text != null && mounted) {
        _keyController.text = clip!.text!;
        setState(() {});
      }
      return;
    }
    setState(() => _loading = true);
    await context.read<LogifyCubit>().login(
      key: key,
      newKey: false,
      isExternalSigner: false,
      context: context,
      onSuccess: _onLoginSuccess,
    );
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loginWithAmber() async {
    setState(() => _loading = true);
    await context.read<LogifyCubit>().loginWithAmber(
      context: context,
      onSuccess: _onLoginSuccess,
    );
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loginWithBunker() async {
    final url = _bunkerController.text.trim();
    if (url.isEmpty) return;
    setState(() => _loading = true);
    await context.read<LogifyCubit>().initRemoteSignerFromBunkerUrl(
      bunkerUrl: url,
      context: context,
      onSuccess: _onLoginSuccess,
    );
    if (mounted) setState(() => _loading = false);
  }

  void _loginWithGoogle() {
    showGoogleLoginSheet(context, onSuccess: _onLoginSuccess);
  }

  @override
  void dispose() {
    _keyController.dispose();
    _bunkerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // No manual navigation on login success: _RootPage (main.dart) already
    // reactively swaps to HomeScreen once YakiProAuthCubit.isLoggedIn flips.
    // A pushReplacement here used to detach the active route from that
    // reactive root, which is why logout would later get stuck showing the
    // last HomeScreen route instead of falling back to this screen.
    return YakiGlassScaffold(
      body: Stack(
        children: [
          const LoginMeshBackground(),
          const LoginGradientBlobs(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, _) {
                final wide = context.isTablet;
                return wide
                    ? LoginWideLayout(
                        step: _step,
                        loading: _loading,
                        obscureKey: _obscureKey,
                        keyController: _keyController,
                        bunkerController: _bunkerController,
                        onStepChanged: _handleStepChanged,
                        onToggleObscure: () =>
                            setState(() => _obscureKey = !_obscureKey),
                        onChanged: _keyChanged,
                        onLoginWithKey: _loginWithKey,
                        onLoginWithAmber: _loginWithAmber,
                        onLoginWithBunker: _loginWithBunker,
                        onLoginWithGoogle: _loginWithGoogle,
                        onLoginSuccess: _onLoginSuccess,
                      )
                    : LoginNarrowLayout(
                        step: _step,
                        loading: _loading,
                        obscureKey: _obscureKey,
                        keyController: _keyController,
                        bunkerController: _bunkerController,
                        onStepChanged: _handleStepChanged,
                        onToggleObscure: () =>
                            setState(() => _obscureKey = !_obscureKey),
                        onChanged: _keyChanged,
                        onLoginWithKey: _loginWithKey,
                        onLoginWithAmber: _loginWithAmber,
                        onLoginWithBunker: _loginWithBunker,
                        onLoginWithGoogle: _loginWithGoogle,
                        onLoginSuccess: _onLoginSuccess,
                      );
              },
            ),
          ),
        ],
      ),
    );
  }
}
