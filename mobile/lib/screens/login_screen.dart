import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/auth_controller.dart';
import '../state/documents_controller.dart';
import '../state/security_logs_controller.dart';
import '../state/submission_controller.dart';
import '../theme/app_theme.dart';

class _DemoCredential {
  const _DemoCredential({
    required this.label,
    required this.identifier,
    required this.pin,
  });

  final String label;
  final String identifier;
  final String pin;
}

const List<_DemoCredential> _demoCredentials = [
  _DemoCredential(
    label: 'Admin FT (Kelola Akun)',
    identifier: 'ADMIN01',
    pin: '123456',
  ),
  _DemoCredential(
    label: 'Sekretaris Panitia',
    identifier: '2420506041',
    pin: '123456',
  ),
  _DemoCredential(
    label: 'Ketua Pelaksana',
    identifier: '2505060012',
    pin: '123456',
  ),
  _DemoCredential(
    label: 'Ketua HIMATIF',
    identifier: '2440506060',
    pin: '244050',
  ),
  _DemoCredential(
    label: 'Wakil Dekan I FT',
    identifier: '197510302021211005',
    pin: '197510',
  ),
  _DemoCredential(
    label: 'Petugas Satpam',
    identifier: 'SAT-UNTIDAR-09',
    pin: '000009',
  ),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _obscurePassword = true;

  final _loginFormKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _loginPasswordCtrl.dispose();
    super.dispose();
  }

  void _fillDemo(_DemoCredential demo) {
    context.read<AuthController>().clearError();
    setState(() {
      _identifierCtrl.text = demo.identifier;
      _loginPasswordCtrl.text = demo.pin;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'Kredensial demo ${demo.label} diisi (${demo.identifier}). Tekan Masuk ke Aplikasi.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _submitLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;
    final auth = context.read<AuthController>();
    final docsCtrl = context.read<DocumentsController>();
    final logsCtrl = context.read<SecurityLogsController>();
    final subCtrl = context.read<SubmissionController>();

    final ok = await auth.login(
      identifier: _identifierCtrl.text.trim(),
      password: _loginPasswordCtrl.text,
    );
    if (!mounted || !ok) return;
    docsCtrl.load();
    logsCtrl.load();
    subCtrl.loadPending();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final isLoading = auth.submitting;

    return Scaffold(
      backgroundColor: AppTheme.bgCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Masuk ke Akun Terdaftar',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Hanya akun yang telah didaftarkan oleh Administrator ValidIn FT UNTIDAR yang dapat masuk.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (auth.errorMessage != null) ...[
                            _buildErrorBanner(auth.errorMessage!),
                            const SizedBox(height: 14),
                          ],
                          _buildLoginForm(auth),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: const Text(
                              'Pendaftaran mandiri dinonaktifkan. Hubungi Administrator ValidIn FT UNTIDAR untuk penerbitan akun resmi.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildDemoAccountsCard(isLoading),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: isLoading
                          ? null
                          : () {
                              context
                                  .read<AuthController>()
                                  .enterGuestVerifyMode();
                              context.read<SecurityLogsController>().load();
                            },
                      icon: const Icon(Icons.qr_code_scanner, size: 18),
                      label: const Text(
                        'Pindai / Cek QR Surat Publik (Tanpa Login)',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.navy900,
                        side: const BorderSide(color: AppTheme.borderStrong),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sistem Validasi & Pengesahan Surat Resmi\nFakultas Teknik Universitas Tidar',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.navy900,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/img/logo_untidar.png',
            width: 40,
            height: 40,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.school, size: 36, color: Colors.amber),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ValidIn FT UNTIDAR',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Portal Pengajuan, Paraf Berjenjang & Verifikasi QR',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDemoAccountsCard(bool isLoading) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AKUN DEMO UJI COBA (KETUK UNTUK ISI OTOMATIS)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: AppTheme.navy900,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _demoCredentials.map((demo) {
                return ActionChip(
                  onPressed: isLoading ? null : () => _fillDemo(demo),
                  backgroundColor: const Color(0xFFF8FAFC),
                  side: const BorderSide(color: AppTheme.borderLight),
                  label: Text(
                    '${demo.label} (${demo.identifier})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.navy900,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 18, color: Color(0xFFB91C1C)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF991B1B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm(AuthController auth) {
    final isLoading = auth.submitting;
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _identifierCtrl,
            textInputAction: TextInputAction.next,
            onChanged: (_) => auth.clearError(),
            decoration: InputDecoration(
              labelText: 'NPM / NIP / ID Akun / Email UNTIDAR',
              hintText: 'Contoh: 2420506041 atau ADMIN01',
              errorText: auth.fieldErrors['identifier'],
              prefixIcon: const Icon(Icons.badge_outlined, size: 20),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'NPM/NIP/Email wajib diisi'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _loginPasswordCtrl,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onChanged: (_) => auth.clearError(),
            onFieldSubmitted: (_) => isLoading ? null : _submitLogin(),
            decoration: InputDecoration(
              labelText: 'PIN / Kata Sandi',
              errorText: auth.fieldErrors['password'],
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                tooltip: _obscurePassword
                    ? 'Tampilkan sandi'
                    : 'Sembunyikan sandi',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'PIN / Kata sandi wajib diisi' : null,
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: isLoading ? null : _submitLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.navy900,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Masuk ke Aplikasi',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Token sesi disimpan terenkripsi pada Secure Storage perangkat (Android Keystore / iOS Keychain).',
            style: TextStyle(
                fontSize: 11, color: AppTheme.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}
