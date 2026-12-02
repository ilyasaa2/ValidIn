import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../state/auth_controller.dart';
import '../state/documents_controller.dart';
import '../state/security_logs_controller.dart';
import '../state/submission_controller.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isRegisterTab = false;
  bool _obscurePassword = true;

  final _loginFormKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  final _registerFormKey = GlobalKey<FormState>();
  final _regNameCtrl = TextEditingController();
  final _regNpmCtrl = TextEditingController();
  final _regPasswordCtrl = TextEditingController();
  String _regRole = 'sekretaris';

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _regNameCtrl.dispose();
    _regNpmCtrl.dispose();
    _regPasswordCtrl.dispose();
    super.dispose();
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

  Future<void> _submitRegister() async {
    if (!_registerFormKey.currentState!.validate()) return;
    final auth = context.read<AuthController>();
    final docsCtrl = context.read<DocumentsController>();
    final logsCtrl = context.read<SecurityLogsController>();
    final subCtrl = context.read<SubmissionController>();

    final ok = await auth.registerStudent(
      name: _regNameCtrl.text.trim(),
      npm: _regNpmCtrl.text.trim(),
      password: _regPasswordCtrl.text,
      role: _regRole,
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
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildModeSwitcher(auth),
                          const SizedBox(height: 18),
                          if (auth.errorMessage != null) ...[
                            _buildErrorBanner(auth.errorMessage!),
                            const SizedBox(height: 14),
                          ],
                          if (_isRegisterTab)
                            _buildRegisterForm(auth)
                          else
                            _buildLoginForm(auth),
                        ],
                      ),
                    ),
                  ),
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

  Widget _buildModeSwitcher(AuthController auth) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          _tabItem(
            title: 'Masuk Akun',
            selected: !_isRegisterTab,
            disabled: auth.submitting,
            onTap: () {
              auth.clearError();
              setState(() => _isRegisterTab = false);
            },
          ),
          _tabItem(
            title: 'Daftar Mahasiswa',
            selected: _isRegisterTab,
            disabled: auth.submitting,
            onTap: () {
              auth.clearError();
              setState(() => _isRegisterTab = true);
            },
          ),
        ],
      ),
    );
  }

  Widget _tabItem({
    required String title,
    required bool selected,
    required bool disabled,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: selected ? Border.all(color: AppTheme.borderLight) : null,
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppTheme.navy900 : AppTheme.textSecondary,
            ),
          ),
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
              labelText: 'NPM / NIP / Email UNTIDAR',
              hintText: 'Contoh: 2420506041',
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

  Widget _buildRegisterForm(AuthController auth) {
    final isLoading = auth.submitting;
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _regNameCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => auth.clearError(),
            decoration: InputDecoration(
              labelText: 'Nama Lengkap Mahasiswa *',
              errorText: auth.fieldErrors['name'],
              prefixIcon: const Icon(Icons.person_outline, size: 20),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            validator: (v) {
              if (v == null || v.trim().length < 3) {
                return 'Nama lengkap minimal 3 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _regNpmCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            onChanged: (_) => auth.clearError(),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: InputDecoration(
              labelText: 'NPM Mahasiswa (10 Digit) *',
              hintText: '2420506041',
              errorText: auth.fieldErrors['npm'],
              prefixIcon: const Icon(Icons.numbers, size: 20),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            validator: (v) {
              if (v == null || !RegExp(r'^[0-9]{10}$').hasMatch(v.trim())) {
                return 'NPM harus 10 digit angka';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _regRole,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Peran di Kepanitiaan *',
              prefixIcon: const Icon(Icons.assignment_ind_outlined, size: 20),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            items: const [
              DropdownMenuItem(
                value: 'sekretaris',
                child: Text('Sekretaris Panitia (Pembuat Surat)',
                    style: TextStyle(fontSize: 13)),
              ),
              DropdownMenuItem(
                value: 'ketua_pelaksana',
                child: Text('Ketua Pelaksana Kegiatan',
                    style: TextStyle(fontSize: 13)),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _regRole = v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _regPasswordCtrl,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onChanged: (_) => auth.clearError(),
            onFieldSubmitted: (_) => isLoading ? null : _submitRegister(),
            decoration: InputDecoration(
              labelText: 'Buat PIN / Kata Sandi (Min. 6 Karakter) *',
              errorText: auth.fieldErrors['password'],
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            validator: (v) {
              if (v == null || v.length < 6) {
                return 'PIN / Kata sandi minimal 6 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: isLoading ? null : _submitRegister,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.sealGreen,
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
                      'Daftar & Masuk Sekarang',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Akun Pejabat (Ketua HIMATIF, Wakil Dekan I) dan Petugas Satpam hanya diterbitkan oleh administrator FT UNTIDAR.',
            style: TextStyle(
                fontSize: 11, color: AppTheme.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}
