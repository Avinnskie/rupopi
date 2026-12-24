import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

/// Unified pure-white Welcome Onboarding + SaaS Authentication experience for
/// Rupopi:
/// - View 0 (Landing): Interactive floating Rupopi IP sticker cloud
///   ([OnboardingStickerCloud]), centered "Uangmu. Kendalimu." headline,
///   primary "Mulai Sekarang" (Sign-Up), secondary "Sudah punya akun? Masuk"
///   (Sign-In), and quiet "Coba dulu tanpa akun" guest demo link.
/// - View 1 (Auth Form): Minimalist pure-white form with interactive Rupi
///   peek-a-boo mascot, Sign in with Apple (iOS), Google Sign-In, Email/Password
///   with live strength meter, and Forgot Password flow.
class AuthTemplate extends StatefulWidget {
  const AuthTemplate({
    super.key,
    required this.isLoading,
    required this.isFirebaseReady,
    this.errorMessage,
    this.infoMessage,
    this.initialShowForm = false,
    required this.onGoogleSignIn,
    this.onAppleSignIn,
    this.showAppleSignIn,
    required this.onEmailSignIn,
    required this.onEmailSignUp,
    required this.onSendPasswordReset,
    required this.onContinueAsGuest,
    required this.onClearMessages,
  });

  final bool isLoading;
  final bool isFirebaseReady;
  final String? errorMessage;
  final String? infoMessage;
  final bool initialShowForm;
  final Future<void> Function() onGoogleSignIn;
  final Future<void> Function()? onAppleSignIn;
  final bool? showAppleSignIn;
  final Future<void> Function(String email, String password) onEmailSignIn;
  final Future<void> Function(
    String fullName,
    String email,
    String password,
    String confirmPassword,
  ) onEmailSignUp;
  final Future<bool> Function(String email) onSendPasswordReset;
  final VoidCallback onContinueAsGuest;
  final VoidCallback onClearMessages;

  @override
  State<AuthTemplate> createState() => _AuthTemplateState();
}

class _AuthTemplateState extends State<AuthTemplate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _welcomeEntranceCtrl;
  late bool _showAuthForm;
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submittedOnce = false;
  bool _passwordFocused = false;
  DateTime? _lastExitAttempt;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _passFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _welcomeMascotCtrl = RupiMascotController();
  final _authMascotCtrl = RupiMascotController();

  @override
  void initState() {
    super.initState();
    _showAuthForm = widget.initialShowForm;
    _welcomeEntranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..forward();
    _passFocus.addListener(_handlePasswordFocus);
    _confirmFocus.addListener(_handlePasswordFocus);
  }

  @override
  void dispose() {
    _welcomeEntranceCtrl.dispose();
    _passFocus.removeListener(_handlePasswordFocus);
    _confirmFocus.removeListener(_handlePasswordFocus);
    _passFocus.dispose();
    _confirmFocus.dispose();
    _welcomeMascotCtrl.dispose();
    _authMascotCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _openAuthForm({required bool isSignUp}) {
    HapticFeedback.selectionClick();
    widget.onClearMessages();
    setState(() {
      _isSignUp = isSignUp;
      _submittedOnce = false;
      _showAuthForm = true;
      _lastExitAttempt = null;
    });
  }

  void _backToWelcome() {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    widget.onClearMessages();
    setState(() {
      _showAuthForm = false;
      _submittedOnce = false;
      _lastExitAttempt = null;
    });
  }

  void _handlePasswordFocus() {
    final focused = _passFocus.hasFocus || _confirmFocus.hasFocus;
    if (focused != _passwordFocused) {
      setState(() => _passwordFocused = focused);
    }
  }

  void _trackTypingLook(String text) {
    final normalizedX = ((text.length / 26.0) * 1.6 - 0.8).clamp(-0.85, 0.85);
    _authMascotCtrl.setLook(Offset(normalizedX, 0.25));
  }

  bool get _isMascotShy {
    if (!_passwordFocused) return false;
    if (_passFocus.hasFocus && _obscurePassword) return true;
    if (_confirmFocus.hasFocus && _obscureConfirm) return true;
    return false;
  }

  RupiMood get _authMascotMood {
    if (_isMascotShy) return RupiMood.shy;
    if (widget.errorMessage != null) return RupiMood.cautious;
    if (_passwordFocused && (!_obscurePassword || !_obscureConfirm)) {
      return RupiMood.wink;
    }
    if (_isSignUp &&
        AuthValidators.evaluatePasswordStrength(_passCtrl.text).score >= 3) {
      return RupiMood.celebrating;
    }
    return RupiMood.happy;
  }

  void _handleSystemBack() {
    if (_showAuthForm) {
      if (_isSignUp && widget.initialShowForm) {
        setState(() {
          _isSignUp = false;
          _submittedOnce = false;
          _lastExitAttempt = null;
        });
        widget.onClearMessages();
        return;
      }
      _backToWelcome();
      return;
    }

    final now = DateTime.now();
    if (_lastExitAttempt != null &&
        now.difference(_lastExitAttempt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastExitAttempt = now;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Tekan kembali sekali lagi untuk keluar dari Rupopi'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleSubmit() async {
    setState(() => _submittedOnce = true);

    final emailErr = AuthValidators.validateEmail(_emailCtrl.text);
    final passErr = _isSignUp
        ? AuthValidators.validateSignUpPassword(_passCtrl.text)
        : AuthValidators.validateLoginPassword(_passCtrl.text);
    final nameErr =
        _isSignUp ? AuthValidators.validateName(_nameCtrl.text) : null;
    final confirmErr = _isSignUp
        ? AuthValidators.validateConfirmPassword(
            _passCtrl.text,
            _confirmCtrl.text,
          )
        : null;

    if (emailErr != null ||
        passErr != null ||
        nameErr != null ||
        confirmErr != null) {
      return;
    }

    FocusScope.of(context).unfocus();
    if (_isSignUp) {
      await widget.onEmailSignUp(
        _nameCtrl.text.trim(),
        _emailCtrl.text.trim(),
        _passCtrl.text,
        _confirmCtrl.text,
      );
    } else {
      await widget.onEmailSignIn(
        _emailCtrl.text.trim(),
        _passCtrl.text,
      );
    }
  }

  void _openForgotPasswordSheet() {
    final resetCtrl = TextEditingController(text: _emailCtrl.text.trim());
    String? localErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SheetHandle(),
                    const Text(
                      'Reset Kata Sandi',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Masukkan email akun Rupopi Anda. Kami akan mengirimkan tautan aman untuk membuat kata sandi baru.',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: resetCtrl,
                      label: 'Email Terdaftar',
                      hint: 'nama@email.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      errorText: localErr,
                      onChanged: (_) {
                        if (localErr != null) {
                          setModalState(() => localErr = null);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    PillButton(
                      label: 'Kirim Tautan Reset',
                      icon: Icons.mark_email_read_outlined,
                      variant: PillButtonVariant.darkSolid,
                      expand: true,
                      isLoading: widget.isLoading,
                      onPressed: () async {
                        final err = AuthValidators.validateEmail(resetCtrl.text);
                        if (err != null) {
                          setModalState(() => localErr = err);
                          return;
                        }
                        final ok =
                            await widget.onSendPasswordReset(resetCtrl.text);
                        if (ok && ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
        backgroundColor: SakuColors.surface,
        resizeToAvoidBottomInset: true,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            final isForm = child.key == const ValueKey<String>('auth_form');
            final slideTween = Tween<Offset>(
              begin: Offset(isForm ? 0.08 : -0.08, 0),
              end: Offset.zero,
            );
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: slideTween.animate(anim),
                child: child,
              ),
            );
          },
          child: _showAuthForm
              ? KeyedSubtree(
                  key: const ValueKey<String>('auth_form'),
                  child: _buildAuthFormView(),
                )
              : KeyedSubtree(
                  key: const ValueKey<String>('welcome_hero'),
                  child: _buildWelcomeLoginHero(),
                ),
        ),
      ),
    );
  }

  /// Unified Main Onboarding + Login Hero:
  /// Interactive floating Rupopi IP character cloud, "Uangmu. Kendalimu.",
  /// stacked Mulailah / Masuk pills, and quiet guest demo link.
  Widget _buildWelcomeLoginHero() {
    return SafeArea(
      top: false,
      child: AnimatedBuilder(
        animation: _welcomeEntranceCtrl,
        builder: (_, _) {
          final t = _welcomeEntranceCtrl.value;
          final textRaw = ((t - 0.54) / 0.30).clamp(0.0, 1.0);
          final textEase = Curves.easeOutCubic.transform(textRaw);
          final ctaRaw = ((t - 0.66) / 0.30).clamp(0.0, 1.0);
          final ctaEase = Curves.easeOutCubic.transform(ctaRaw);

          return Column(
            children: [
              // Upper ~52% interactive floating sticker cloud on pure white
              Expanded(
                flex: 52,
                child: OnboardingStickerCloud(
                  entranceProgress: t,
                  mascotController: _welcomeMascotCtrl,
                ),
              ),

              // Lower centered editorial headline + unified login/register CTAs
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 2, 26, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: textEase,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - textEase) * 18),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Uangmu.\nKendalimu.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.1,
                                height: 1.08,
                              ),
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Catat pengeluaran secepat foto & suara, pisahkan titipan, dan wujudkan tabunganmu bareng Rupi.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    Opacity(
                      opacity: ctaEase,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - ctaEase) * 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Primary Dark Ink CTA -> Create Account / Start
                            BouncyTap(
                              scaleDown: 0.97,
                              onTap: widget.isLoading
                                  ? null
                                  : () => _openAuthForm(isSignUp: true),
                              child: Container(
                                width: double.infinity,
                                height: 52,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: SakuColors.ink,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Mulai Sekarang',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Soft Secondary CTA -> Sign In for existing users
                            BouncyTap(
                              scaleDown: 0.97,
                              onTap: widget.isLoading
                                  ? null
                                  : () => _openAuthForm(isSignUp: false),
                              child: Container(
                                width: double.infinity,
                                height: 50,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: SakuColors.softSurface,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Sudah punya akun? Masuk',
                                  style: TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Quiet Guest Demo link
                            TextButton(
                              onPressed: widget.isLoading
                                  ? null
                                  : widget.onContinueAsGuest,
                              style: TextButton.styleFrom(
                                foregroundColor: SakuColors.inkMuted,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Coba dulu tanpa akun',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Minimalist Pure-White Auth Form with Interactive Rupi Peek-a-Boo,
  /// Sign in with Apple (iOS), Google Sign-In, Email Sign-In / Sign-Up, & Reset.
  Widget _buildAuthFormView() {
    final nameErr = _submittedOnce && _isSignUp
        ? AuthValidators.validateName(_nameCtrl.text)
        : null;
    final emailErr =
        _submittedOnce ? AuthValidators.validateEmail(_emailCtrl.text) : null;
    final passErr = _submittedOnce
        ? (_isSignUp
            ? AuthValidators.validateSignUpPassword(_passCtrl.text)
            : AuthValidators.validateLoginPassword(_passCtrl.text))
        : null;
    final confirmErr = _submittedOnce && _isSignUp
        ? AuthValidators.validateConfirmPassword(
            _passCtrl.text,
            _confirmCtrl.text,
          )
        : null;

    return SafeArea(
      child: Column(
        children: [
          // Top Back bar returning smoothly to the Welcome Hero
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Tooltip(
                  message: 'Kembali',
                  child: BouncyTap(
                    scaleDown: 0.9,
                    onTap: widget.isLoading ? null : _backToWelcome,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: SakuColors.softSurface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 19,
                        color: SakuColors.ink,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed:
                      widget.isLoading ? null : widget.onContinueAsGuest,
                  style: TextButton.styleFrom(
                    foregroundColor: SakuColors.inkMuted,
                    minimumSize: const Size(38, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text(
                    'Mode Tamu',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Brand Header with Interactive Rive-ready Peek-a-Boo Rupi
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 58,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: SakuColors.limeSoft,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    SakuColors.limeDeep.withValues(alpha: 0.35),
                                width: 1.2,
                              ),
                            ),
                            child: RupiInteractiveMascot(
                              width: 56,
                              height: 48,
                              mood: _authMascotMood,
                              isShy: _isMascotShy,
                              isStarry: _authMascotMood == RupiMood.celebrating,
                              controller: _authMascotCtrl,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isSignUp
                                      ? 'Buat Akun Rupopi'
                                      : 'Masuk ke Rupopi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isSignUp
                                      ? 'Gratis untuk mulai atur keuanganmu'
                                      : 'Lanjutkan catatan & tabunganmu',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Minimalist Pure-White Hairline Auth Container
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: SakuColors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Sign in with Apple (shown on iOS per App Store Guideline 4.8)
                            if (widget.onAppleSignIn != null &&
                                (widget.showAppleSignIn ??
                                    (!kIsWeb &&
                                        defaultTargetPlatform ==
                                            TargetPlatform.iOS))) ...[
                              PillButton(
                                label: 'Lanjutkan dengan Apple',
                                icon: Icons.apple_rounded,
                                variant: PillButtonVariant.darkSolid,
                                expand: true,
                                isLoading: widget.isLoading,
                                onPressed: widget.onAppleSignIn,
                              ),
                              const SizedBox(height: 10),
                            ],

                            // Google Sign-In Secondary OAuth Button
                            PillButton(
                              label: 'Lanjutkan dengan Google',
                              icon: Icons.g_mobiledata_rounded,
                              variant: PillButtonVariant.light,
                              expand: true,
                              isLoading: widget.isLoading,
                              onPressed: widget.onGoogleSignIn,
                            ),
                            const SizedBox(height: 14),
                            const Row(
                              children: [
                                Expanded(
                                  child: Divider(color: SakuColors.border),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    'atau dengan email',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(color: SakuColors.border),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            SegmentedPill<bool>(
                              selected: _isSignUp,
                              onChanged: (v) {
                                widget.onClearMessages();
                                setState(() {
                                  _isSignUp = v;
                                  _submittedOnce = false;
                                });
                              },
                              items: const [
                                (value: false, label: 'Masuk'),
                                (value: true, label: 'Daftar Baru'),
                              ],
                            ),
                            const SizedBox(height: 14),

                            if (_isSignUp) ...[
                              AppTextField(
                                controller: _nameCtrl,
                                label: 'Nama Lengkap',
                                hint: 'Dimas Pratama',
                                prefixIcon: Icons.person_outline_rounded,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                errorText: nameErr,
                                onChanged: (v) {
                                  _trackTypingLook(v);
                                  setState(() {});
                                },
                              ),
                              const SizedBox(height: 12),
                            ],

                            AppTextField(
                              controller: _emailCtrl,
                              label: 'Email',
                              hint: 'nama@email.com',
                              prefixIcon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              errorText: emailErr,
                              onChanged: (v) {
                                _trackTypingLook(v);
                                setState(() {});
                              },
                            ),
                            const SizedBox(height: 12),

                            AppTextField(
                              controller: _passCtrl,
                              focusNode: _passFocus,
                              label: 'Kata Sandi',
                              hint: _isSignUp
                                  ? 'Min. 8 karakter (huruf & angka)'
                                  : 'Masukkan kata sandi',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: _isSignUp
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              autofillHints: _isSignUp
                                  ? const [AutofillHints.newPassword]
                                  : const [AutofillHints.password],
                              errorText: passErr,
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Tampilkan sandi'
                                    : 'Sembunyikan sandi',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 19,
                                  color: SakuColors.inkMuted,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) {
                                if (!_isSignUp) _handleSubmit();
                              },
                            ),

                            if (_isSignUp) ...[
                              const SizedBox(height: 8),
                              PasswordStrengthMeter(password: _passCtrl.text),
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: _confirmCtrl,
                                focusNode: _confirmFocus,
                                label: 'Konfirmasi Kata Sandi',
                                hint: 'Ulangi kata sandi',
                                prefixIcon: Icons.verified_user_outlined,
                                obscureText: _obscureConfirm,
                                textInputAction: TextInputAction.done,
                                errorText: confirmErr,
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirm
                                      ? 'Tampilkan konfirmasi'
                                      : 'Sembunyikan konfirmasi',
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 19,
                                    color: SakuColors.inkMuted,
                                  ),
                                ),
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _handleSubmit(),
                              ),
                            ] else ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: widget.isLoading
                                      ? null
                                      : _openForgotPasswordSheet,
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                  ),
                                  child: const Text(
                                    'Lupa Kata Sandi?',
                                    style: TextStyle(
                                      color: SakuColors.ink,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],

                            if (widget.errorMessage != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color:
                                      SakuColors.danger.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 17,
                                      color: SakuColors.danger,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.errorMessage!,
                                        style: const TextStyle(
                                          color: SakuColors.danger,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            if (widget.infoMessage != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: SakuColors.pastelMint
                                      .withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 17,
                                      color: SakuColors.positive,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.infoMessage!,
                                        style: const TextStyle(
                                          color: SakuColors.positive,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 14),
                            PillButton(
                              label: _isSignUp
                                  ? 'Daftar Akun Rupopi'
                                  : 'Masuk dengan Email',
                              icon: _isSignUp
                                  ? Icons.person_add_alt_1_rounded
                                  : Icons.login_rounded,
                              variant: PillButtonVariant.darkSolid,
                              expand: true,
                              isLoading: widget.isLoading,
                              onPressed: _handleSubmit,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
