import 'package:device_preview/device_preview.dart';
import 'package:device_preview/presets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'core/api_client.dart';
import 'core/api_config.dart';
import 'data/models.dart';
import 'data/validin_repository.dart';
import 'platform/flutter_stores.dart';
import 'screens/login_screen.dart';
import 'screens/review_screen.dart';
import 'screens/submit_screen.dart';
import 'state/auth_controller.dart';
import 'state/documents_controller.dart';
import 'state/security_logs_controller.dart';
import 'state/submission_controller.dart';
import 'theme/app_theme.dart';
import 'ui/widgets/state_view.dart';
import 'utils/schedule_validator.dart';

void main() {
  if (!kReleaseMode) {
    DevicePreviewBindingMixin.latchConfiguration(
      initialSimulation: DevicePresets.iPhone16.resolve(),
    );
    DevicePreview.enable();
  }

  final repo = ValidInRepository(
    api: ApiClient(),
    store: PrefsKeyValueStore(),
    tokens: SecureTokenStore(),
  );

  runApp(ValidInMobileApp(repository: repo));
}

class ValidInMobileApp extends StatelessWidget {
  const ValidInMobileApp({
    super.key,
    required this.repository,
  });

  final ValidInRepository repository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ValidInRepository>.value(value: repository),
        ChangeNotifierProvider<AuthController>(
          create: (_) => AuthController(repository)..restore(),
        ),
        ChangeNotifierProvider<DocumentsController>(
          create: (_) => DocumentsController(repository),
        ),
        ChangeNotifierProvider<SubmissionController>(
          create: (_) => SubmissionController(repository)..loadPending(),
        ),
        ChangeNotifierProvider<SecurityLogsController>(
          create: (_) => SecurityLogsController(repository),
        ),
      ],
      child: MaterialApp(
        title: 'ValidIn FT UNTIDAR - Layanan Surat & Verifikasi QR',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (auth.restoring) {
      return const Scaffold(
        backgroundColor: AppTheme.bgCanvas,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return auth.canEnterApp ? const MainShell() : const LoginScreen();
  }
}

// ── Main Shell ───────────────────────────────────────────────────────────────

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _tabIndex;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    final role = context.read<AuthController>().currentRole;
    _tabIndex = role == 'satpam' ? 3 : 0;

    _lifecycleListener = AppLifecycleListener(
      onResume: _syncOnForeground,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialFetchAndSync();
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _initialFetchAndSync() async {
    if (!mounted) return;
    final auth = context.read<AuthController>();
    final docsCtrl = context.read<DocumentsController>();
    final logsCtrl = context.read<SecurityLogsController>();
    final subCtrl = context.read<SubmissionController>();

    await subCtrl.loadPending();
    if (!mounted) return;

    if (auth.loggedIn && subCtrl.pendingCount > 0) {
      final report = await subCtrl.syncPending();
      if (mounted && report != null && report.sent > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Sinkron otomatis: ${report.sent} pengajuan offline berhasil dikirim ke server.'),
            backgroundColor: AppTheme.sealGreen,
          ),
        );
      }
    }

    if (!mounted) return;
    if (!auth.isGuestMode) {
      docsCtrl.load();
    }
    logsCtrl.load();
  }

  Future<void> _syncOnForeground() async {
    if (!mounted) return;
    final auth = context.read<AuthController>();
    final subCtrl = context.read<SubmissionController>();
    final docsCtrl = context.read<DocumentsController>();

    if (auth.loggedIn && subCtrl.pendingCount > 0) {
      final report = await subCtrl.syncPending();
      if (mounted && report != null && report.sent > 0) {
        await docsCtrl.load();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Aplikasi aktif kembali: ${report.sent} antrean offline berhasil disinkronkan.'),
            backgroundColor: AppTheme.sealGreen,
          ),
        );
      }
    }
  }

  void _switchTab(int i) => setState(() => _tabIndex = i);

  Future<void> _confirmAndLogout() async {
    final auth = context.read<AuthController>();
    final subCtrl = context.read<SubmissionController>();
    final docsCtrl = context.read<DocumentsController>();
    final logsCtrl = context.read<SecurityLogsController>();

    if (auth.isGuestMode || subCtrl.pendingCount == 0) {
      await auth.logout();
      docsCtrl.reset();
      logsCtrl.reset();
      return;
    }

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Masih Ada Antrean Offline'),
        content: Text(
          'Terdapat ${subCtrl.pendingCount} pengajuan surat di antrean perangkat yang belum terkirim ke server. Bagaimana Anda ingin melanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Batal'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'keep'),
            child: const Text('Keluar & Simpan Antrean'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.sealRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Keluar & Hapus Antrean'),
          ),
        ],
      ),
    );

    if (choice == 'keep') {
      await auth.logout(clearQueue: false);
      docsCtrl.reset();
      logsCtrl.reset();
    } else if (choice == 'discard') {
      await auth.logout(clearQueue: true);
      await subCtrl.loadPending();
      docsCtrl.reset();
      logsCtrl.reset();
    }
  }

  void _showAccountModal() {
    final auth = context.read<AuthController>();
    final docsCtrl = context.read<DocumentsController>();
    final profile = auth.activeProfile;
    final usingCache = docsCtrl.isFromCache;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppTheme.navy900,
                      foregroundColor: Colors.white,
                      child: Icon(
                        auth.isGuestMode
                            ? Icons.qr_code_scanner
                            : Icons.verified_user,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy900,
                            ),
                          ),
                          Text(
                            '${profile.roleLabel} (${profile.idNum})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.dept,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        profile.dutyDesc,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          Icon(
                            usingCache
                                ? Icons.cloud_off_outlined
                                : Icons.cloud_done_outlined,
                            size: 16,
                            color: usingCache
                                ? AppTheme.sealAmber
                                : AppTheme.sealGreen,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              usingCache
                                  ? 'Mode Offline (Cache Lokal)'
                                  : 'Terhubung ke ${ApiConfig.webOrigin}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: usingCache
                                    ? AppTheme.sealAmber
                                    : AppTheme.sealGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (auth.currentRole == 'admin') ...[
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showAdminCreateAccountDialog();
                      },
                      icon: const Icon(Icons.person_add_alt_1, size: 18),
                      label: const Text('Daftarkan Akun Baru (Admin)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.navy900,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Tutup'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _confirmAndLogout();
                          },
                          icon: Icon(
                            auth.isGuestMode ? Icons.login : Icons.logout,
                            size: 16,
                          ),
                          label:
                              Text(auth.isGuestMode ? 'Masuk Akun' : 'Keluar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: auth.isGuestMode
                                ? AppTheme.navy900
                                : AppTheme.sealRed,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminCreateAccountDialog() async {
    final nameCtrl = TextEditingController();
    final idCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String selectedRole = 'sekretaris';
    String? localErr;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isStudent = selectedRole == 'sekretaris' ||
              selectedRole == 'ketua_pelaksana' ||
              selectedRole == 'ketua_himatif';
          return AlertDialog(
            title: const Text('Daftarkan Akun Baru (Admin)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Peran Akun',
                      labelStyle: TextStyle(fontSize: 13),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'sekretaris',
                        child: Text('Sekretaris Panitia'),
                      ),
                      DropdownMenuItem(
                        value: 'ketua_pelaksana',
                        child: Text('Ketua Pelaksana'),
                      ),
                      DropdownMenuItem(
                        value: 'ketua_himatif',
                        child: Text('Ketua HIMATIF'),
                      ),
                      DropdownMenuItem(
                        value: 'wadek',
                        child: Text('Wakil Dekan I FT'),
                      ),
                      DropdownMenuItem(
                        value: 'satpam',
                        child: Text('Petugas Satpam'),
                      ),
                      DropdownMenuItem(
                        value: 'admin',
                        child: Text('Administrator FT'),
                      ),
                    ],
                    onChanged: saving
                        ? null
                        : (v) {
                            if (v != null) {
                              setDialogState(() {
                                selectedRole = v;
                                localErr = null;
                              });
                            }
                          },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap *',
                      labelStyle: TextStyle(fontSize: 13),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: idCtrl,
                    decoration: InputDecoration(
                      labelText: isStudent
                          ? 'NPM Mahasiswa (10 Digit) *'
                          : 'NIP / ID Resmi *',
                      labelStyle: const TextStyle(fontSize: 13),
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pinCtrl,
                    decoration: const InputDecoration(
                      labelText: 'PIN / Kata Sandi Awal (Min. 6) *',
                      labelStyle: TextStyle(fontSize: 13),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (localErr != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      localErr!,
                      style: const TextStyle(
                        color: AppTheme.sealRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() {
                          saving = true;
                          localErr = null;
                        });
                        final auth = context.read<AuthController>();
                        final created = await auth.adminCreateUser(
                          name: nameCtrl.text.trim(),
                          idNum: idCtrl.text.trim(),
                          password: pinCtrl.text,
                          role: selectedRole,
                        );
                        if (!ctx.mounted) return;
                        if (created == null) {
                          setDialogState(() {
                            saving = false;
                            localErr = auth.errorMessage ??
                                'Gagal mendaftarkan akun baru.';
                          });
                          return;
                        }
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Akun ${created.name} (${created.idNum}) berhasil didaftarkan.'),
                            backgroundColor: AppTheme.sealGreen,
                          ),
                        );
                      },
                child: Text(saving ? 'Menyimpan...' : 'Daftarkan'),
              ),
            ],
          );
        },
      ),
    );

    nameCtrl.dispose();
    idCtrl.dispose();
    pinCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final subCtrl = context.watch<SubmissionController>();
    final profile = auth.activeProfile;
    final guestOnly = auth.isGuestMode;
    final pendingCount = subCtrl.pendingCount;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/img/logo_untidar.png',
              width: 26,
              height: 26,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.school, size: 24, color: Colors.amber),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ValidIn Mobile',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'FAKULTAS TEKNIK UNTIDAR',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      color: Color(0xFFCBD5E1),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!kReleaseMode)
            PopupMenuButton<String>(
              tooltip: 'Ganti Perangkat Simulasi',
              icon: const Icon(Icons.devices, size: 20, color: Colors.white70),
              offset: const Offset(0, 40),
              color: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Color(0xFF334155)),
              ),
              onSelected: (val) {
                final ctrl = DevicePreview.maybeController;
                if (ctrl == null) return;
                switch (val) {
                  case 'iphone16':
                    ctrl.applyPreset(DevicePresets.iPhone16);
                    break;
                  case 's25':
                    ctrl.applyPreset(DevicePresets.galaxyS25);
                    break;
                  case 'pixel9':
                    ctrl.applyPreset(DevicePresets.pixel9);
                    break;
                  case 'ipad10':
                    ctrl.applyPreset(DevicePresets.iPad10);
                    break;
                  case 'rotate':
                    final current =
                        ctrl.simulation?.orientation ?? Orientation.portrait;
                    ctrl.setOrientation(
                      current == Orientation.portrait
                          ? Orientation.landscape
                          : Orientation.portrait,
                    );
                    break;
                  case 'fullscreen':
                    ctrl.reset();
                    break;
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'iphone16',
                  child: Row(
                    children: [
                      Icon(Icons.phone_iphone, size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('iPhone 16 (iOS)',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 's25',
                  child: Row(
                    children: [
                      Icon(Icons.phone_android, size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Galaxy S25 (Android)',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'pixel9',
                  child: Row(
                    children: [
                      Icon(Icons.smartphone, size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Pixel 9 (Android)',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'ipad10',
                  child: Row(
                    children: [
                      Icon(Icons.tablet_mac, size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('iPad (10th gen)',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuDivider(height: 1),
                PopupMenuItem(
                  value: 'rotate',
                  child: Row(
                    children: [
                      Icon(Icons.screen_rotation,
                          size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Putar Orientasi',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'fullscreen',
                  child: Row(
                    children: [
                      Icon(Icons.fullscreen, size: 18, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Tampilan Penuh (Reset)',
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: InkWell(
              onTap: _showAccountModal,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      guestOnly ? Icons.login : Icons.person_outline,
                      size: 15,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      guestOnly ? 'Masuk' : profile.roleLabel.split(' ').first,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: guestOnly
          ? const ScanTab()
          : IndexedStack(
              index: _tabIndex,
              children: [
                HomeTab(onNavigate: _switchTab),
                SubmitScreen(
                  onSubmitted: () => _switchTab(0),
                  isTab: true,
                ),
                const PassQrTab(),
                const ScanTab(),
              ],
            ),
      bottomNavigationBar: guestOnly
          ? null
          : BottomNavigationBar(
              currentIndex: _tabIndex,
              onTap: _switchTab,
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.description_outlined),
                  activeIcon: Icon(Icons.description),
                  label: 'Surat',
                ),
                BottomNavigationBarItem(
                  icon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    backgroundColor: AppTheme.sealRed,
                    child: const Icon(Icons.add_circle_outline),
                  ),
                  activeIcon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    backgroundColor: AppTheme.sealRed,
                    child: const Icon(Icons.add_circle),
                  ),
                  label: 'Ajukan',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.shield_outlined),
                  activeIcon: Icon(Icons.shield),
                  label: 'Pass QR',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.qr_code_scanner),
                  activeIcon: Icon(Icons.qr_code_scanner),
                  label: 'Scan',
                ),
              ],
            ),
    );
  }
}

// ── TAB 1: HOME (Layar Baca #1 dengan StateView + Pull-to-Refresh) ──────────

class HomeTab extends StatefulWidget {
  final void Function(int) onNavigate;
  const HomeTab({super.key, required this.onNavigate});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _filter = 'all';
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LetterDocument> _applyFilter(List<LetterDocument> source) {
    var docs = source.toList();
    if (_filter == 'active') {
      docs = docs
          .where((d) => d.status != 'disetujui' && d.status != 'ditolak')
          .toList();
    } else if (_filter == 'approved') {
      docs = docs.where((d) => d.status == 'disetujui').toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      docs = docs.where((d) {
        return d.title.toLowerCase().contains(q) ||
            d.regNumber.toLowerCase().contains(q) ||
            d.location.toLowerCase().contains(q) ||
            d.submitterName.toLowerCase().contains(q);
      }).toList();
    }
    return docs;
  }

  Future<void> _refreshHome() async {
    final subCtrl = context.read<SubmissionController>();
    final docsCtrl = context.read<DocumentsController>();
    if (subCtrl.pendingCount > 0) {
      await subCtrl.syncPending();
    }
    await docsCtrl.load();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final docsCtrl = context.watch<DocumentsController>();
    final subCtrl = context.watch<SubmissionController>();

    final all = docsCtrl.currentDocs;
    final countAll = all.length;
    final countActive = all
        .where((d) => d.status != 'disetujui' && d.status != 'ditolak')
        .length;
    final countApproved = all.where((d) => d.status == 'disetujui').length;
    final profile = auth.activeProfile;
    final canCreate = auth.currentRole == 'sekretaris' ||
        auth.currentRole == 'ketua_pelaksana';

    return RefreshIndicator(
      onRefresh: _refreshHome,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
            children: [
              if (subCtrl.pendingCount > 0) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: subCtrl.failedPendingCount > 0
                        ? const Color(0xFFFEF2F2)
                        : AppTheme.sealAmberBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: subCtrl.failedPendingCount > 0
                          ? const Color(0xFFFCA5A5)
                          : AppTheme.sealAmberBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        subCtrl.failedPendingCount > 0
                            ? Icons.error_outline
                            : Icons.schedule_send,
                        size: 18,
                        color: subCtrl.failedPendingCount > 0
                            ? AppTheme.sealRed
                            : AppTheme.sealAmber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subCtrl.failedPendingCount > 0
                              ? '${subCtrl.failedPendingCount} pengajuan antrean ditolak server (bentrok/validasi). Buka tab Ajukan untuk memperbaiki.'
                              : '${subCtrl.pendingCount} pengajuan tersimpan di antrean offline perangkat.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: subCtrl.failedPendingCount > 0
                                ? const Color(0xFF991B1B)
                                : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigate(1),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 38),
                        ),
                        child: const Text(
                          'Lihat Antrean',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Permohonan Surat',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navy900)),
                        Text('${profile.name} (${profile.roleLabel})',
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.textSecondary)),
                      ],
                    ),
                  ),
                  if (canCreate)
                    SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () => widget.onNavigate(1),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Ajukan'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.navy900,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          textStyle: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  hintText: 'Cari nomor surat, perihal, atau gedung...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          tooltip: 'Hapus pencarian',
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.borderLight),
                  ),
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chip('all', 'Semua ($countAll)'),
                    const SizedBox(width: 8),
                    _chip('active', 'Berjalan ($countActive)'),
                    const SizedBox(width: 8),
                    _chip('approved', 'Disetujui ($countApproved)'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              StateView<List<LetterDocument>>(
                state: docsCtrl.state,
                onRetry: () => docsCtrl.load(),
                isEmpty: (docs) => _applyFilter(docs).isEmpty,
                emptyTitle: _query.isNotEmpty
                    ? 'Tidak ditemukan surat dengan kata kunci "$_query".'
                    : 'Belum ada permohonan surat dalam kategori ini.',
                emptySubtitle:
                    'Tarik layar ke bawah untuk memuat ulang data terbaru dari server.',
                builder: (docs) {
                  final filtered = _applyFilter(docs);
                  return Column(
                    children: filtered
                        .map(
                          (doc) => _LetterCard(
                            doc: doc,
                            onOpenPass: () {
                              docsCtrl.selectPassDoc(doc.id);
                              widget.onNavigate(2);
                            },
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String filter, String label) {
    final active = _filter == filter;
    return InkWell(
      onTap: () => setState(() => _filter = filter),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppTheme.navy900 : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active ? AppTheme.navy900 : AppTheme.borderStrong),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}

// ── Letter Card ──────────────────────────────────────────────────────────────

class _LetterCard extends StatelessWidget {
  final LetterDocument doc;
  final VoidCallback onOpenPass;
  const _LetterCard({
    required this.doc,
    required this.onOpenPass,
  });

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Berkas Surat?'),
        content: Text(
            'Apakah Anda yakin ingin menghapus berkas surat "${doc.regNumber}" dari arsip ValidIn? Tindakan ini tidak dapat dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final docsCtrl = context.read<DocumentsController>();
              final res = await docsCtrl.delete(doc.id);
              if (!ctx.mounted || !context.mounted) return;
              Navigator.pop(ctx);
              if (!res.isOk) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.errorMessage ?? 'Gagal menghapus surat.'),
                    backgroundColor: AppTheme.sealRed,
                  ),
                );
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(
                        'Berkas surat ${doc.regNumber} berhasil dihapus.')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Berkas'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final role = auth.currentRole;
    final currentUserId = auth.user?.idNum.trim() ?? '';
    final canDelete = !doc.isApproved &&
        ['menunggu_sekretaris', 'menunggu_pelaksana', 'revisi', 'perlu_revisi']
            .contains(doc.status) &&
        role == 'sekretaris' &&
        (doc.secretaryNim.trim().isEmpty ||
            currentUserId.isEmpty ||
            currentUserId == doc.secretaryNim.trim());

    final isStopped = doc.isRevision || doc.status == 'dicabut';
    final s1 = doc.secretaryApproval != null ? 'done' : 'waiting';
    final s2 = doc.pelaksanaApproval != null
        ? 'done'
        : (!isStopped && doc.secretaryApproval != null ? 'active' : 'waiting');
    final s3 = doc.ketuaApproval != null
        ? 'done'
        : (!isStopped && doc.pelaksanaApproval != null ? 'active' : 'waiting');
    final s4 = doc.pembinaApproval != null
        ? 'done'
        : (!isStopped && doc.ketuaApproval != null ? 'active' : 'waiting');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc.regNumber,
                          style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: AppTheme.textSecondary)),
                      const SizedBox(height: 3),
                      Text(doc.title,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.navy900)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(doc.status),
              ],
            ),
            const SizedBox(height: 10),
            _metaRow(Icons.apartment, 'Lokasi: ${doc.location}'),
            const SizedBox(height: 4),
            _metaRow(Icons.calendar_today,
                'Waktu: ${doc.eventDate} (${doc.eventTime})'),
            const SizedBox(height: 10),
            _Stepper(
              stages: [
                _StepData(
                    label: 'Sekretaris Panitia',
                    state: s1,
                    sub: doc.secretaryApproval != null
                        ? '(${doc.secretaryApproval!.by})'
                        : ''),
                _StepData(
                    label: 'Ketua Pelaksana',
                    state: s2,
                    sub: doc.pelaksanaApproval != null
                        ? '(${doc.pelaksanaApproval!.by})'
                        : ''),
                if (doc.requiresKetua)
                  _StepData(
                      label: 'Ketua HIMATIF',
                      state: s3,
                      sub: doc.ketuaApproval != null
                          ? '(${doc.ketuaApproval!.by})'
                          : ''),
                if (doc.requiresPembina)
                  _StepData(
                      label: 'Wakil Dekan I FT',
                      state: doc.requiresKetua
                          ? s4
                          : (doc.pembinaApproval != null
                              ? 'done'
                              : (!isStopped && doc.pelaksanaApproval != null
                                  ? 'active'
                                  : 'waiting')),
                      sub: doc.pembinaApproval != null
                          ? '(${doc.pembinaApproval!.by})'
                          : ''),
              ],
              isComplete: doc.isApproved,
            ),
            if (doc.dispositionNote.isNotEmpty) ...[
              const SizedBox(height: 10),
              _DispositionCard(doc.dispositionNote),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReviewScreen(doc: doc),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textPrimary,
                        side: const BorderSide(color: AppTheme.borderStrong),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Lihat Berkas',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: doc.isApproved
                        ? ElevatedButton.icon(
                            onPressed: onOpenPass,
                            icon: const Icon(Icons.shield, size: 14),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Pass QR',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.navy900,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                          )
                        : ElevatedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ReviewScreen(doc: doc),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.untidarBlue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Tinjau / Paraf',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                  ),
                ),
                if (canDelete) ...[
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      onPressed: () => _confirmDelete(context),
                      tooltip: 'Hapus Berkas',
                      icon: const Icon(Icons.delete_outline,
                          size: 19, color: Color(0xFFDC2626)),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: AppTheme.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _StepData {
  final String label;
  final String state;
  final String sub;
  const _StepData(
      {required this.label, required this.state, required this.sub});
}

class _Stepper extends StatelessWidget {
  final List<_StepData> stages;
  final bool isComplete;
  const _Stepper({required this.stages, required this.isComplete});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          for (var i = 0; i < stages.length; i++) ...[
            Row(
              children: [
                _dot(stages[i].state, i + 1),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textPrimary),
                      children: [
                        TextSpan(
                          text: stages[i].label,
                          style: TextStyle(
                            fontWeight: stages[i].state == 'active'
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: stages[i].state == 'done'
                                ? AppTheme.sealGreen
                                : (stages[i].state == 'active'
                                    ? AppTheme.navy900
                                    : AppTheme.textSecondary),
                          ),
                        ),
                        if (stages[i].sub.isNotEmpty)
                          TextSpan(
                            text: ' ${stages[i].sub}',
                            style: const TextStyle(
                                fontSize: 10, color: AppTheme.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (i < stages.length - 1) const SizedBox(height: 6),
          ],
          if (isComplete) ...[
            const Divider(height: 14),
            const Row(
              children: [
                Icon(Icons.qr_code_2, size: 15, color: AppTheme.sealGreen),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'QR Code Pengesahan Aktif — Siap Dipindai Satpam',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.sealGreen),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _dot(String state, int num) {
    Color bg;
    Color fg;
    Widget child;
    if (state == 'done') {
      bg = AppTheme.sealGreen;
      fg = Colors.white;
      child = const Icon(Icons.check, size: 11, color: Colors.white);
    } else if (state == 'active') {
      bg = AppTheme.navy900;
      fg = Colors.white;
      child = Text('$num',
          style:
              TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: fg));
    } else {
      bg = const Color(0xFFE2E8F0);
      fg = AppTheme.textSecondary;
      child = Text('$num',
          style:
              TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: fg));
    }
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: child,
    );
  }
}

class _DispositionCard extends StatelessWidget {
  final String note;
  const _DispositionCard(this.note);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFCA8A04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DISPOSISI WAKIL DEKAN I FT:',
            style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Color(0xFF854D0E),
                letterSpacing: 0.5),
          ),
          const SizedBox(height: 2),
          Text(
            '"$note"',
            style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Color(0xFF713F12)),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge(this.status);

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color border;
    Color text;
    String label;
    switch (status) {
      case 'disetujui':
        bg = AppTheme.sealGreenBg;
        border = AppTheme.sealGreenBorder;
        text = AppTheme.sealGreen;
        label = 'Disetujui';
        break;
      case 'dicabut':
        bg = const Color(0xFFFEF2F2);
        border = const Color(0xFFFECACA);
        text = AppTheme.sealRed;
        label = 'Dicabut';
        break;
      case 'revisi':
      case 'perlu_revisi':
        bg = const Color(0xFFFEF2F2);
        border = const Color(0xFFFECACA);
        text = AppTheme.sealRed;
        label = 'Perlu Revisi';
        break;
      case 'menunggu_pembina':
        bg = AppTheme.sealAmberBg;
        border = AppTheme.sealAmberBorder;
        text = AppTheme.sealAmber;
        label = 'Meja Wadek';
        break;
      case 'menunggu_ketua':
        bg = const Color(0xFFE0F2FE);
        border = const Color(0xFFBAE6FD);
        text = const Color(0xFF0369A1);
        label = 'Meja HIMATIF';
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        border = AppTheme.borderStrong;
        text = AppTheme.navy900;
        label = 'Meja Panitia';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w700, color: text)),
    );
  }
}

// ── TAB 3: PASS QR (Layar Baca #2 dengan StateView + Pull-to-Refresh) ───────

class PassQrTab extends StatelessWidget {
  const PassQrTab({super.key});

  @override
  Widget build(BuildContext context) {
    final docsCtrl = context.watch<DocumentsController>();

    return RefreshIndicator(
      onRefresh: () => docsCtrl.load(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Pass Izin Resmi Satpam',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy900)),
              const SizedBox(height: 2),
              const Text(
                  'Tunjukkan layar ini langsung di depan petugas Satpam di pos jaga FT UNTIDAR.',
                  style:
                      TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const SizedBox(height: 14),
              StateView<List<LetterDocument>>(
                state: docsCtrl.state,
                onRetry: () => docsCtrl.load(),
                emptyIcon: Icons.shield_outlined,
                isEmpty: (docs) => docs.where((d) => d.isApproved).isEmpty,
                emptyTitle: 'Belum Ada Pass QR Sah',
                emptySubtitle:
                    'Pass QR resmi diterbitkan otomatis setelah surat selesai disahkan.',
                builder: (docs) {
                  final approvedDocs = docs.where((d) => d.isApproved).toList();
                  final selectedId = docsCtrl.selectedPassDocId;
                  LetterDocument? approved;
                  if (selectedId != null) {
                    for (final d in approvedDocs) {
                      if (d.id == selectedId) {
                        approved = d;
                        break;
                      }
                    }
                  }

                  if (approved == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code_2,
                                  size: 18, color: AppTheme.navy900),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Pilih salah satu surat yang telah disetujui (${approvedDocs.length}) untuk menampilkan Pass QR resminya.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...approvedDocs.map(
                          (doc) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              onTap: () => docsCtrl.selectPassDoc(doc.id),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppTheme.sealGreenBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: AppTheme.sealGreenBorder),
                                      ),
                                      child: const Icon(
                                        Icons.shield,
                                        size: 20,
                                        color: AppTheme.sealGreen,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            doc.regNumber,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontFamily: 'monospace',
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            doc.title,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.navy900,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${doc.location} • ${doc.eventDate}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                      color: AppTheme.navy900,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final selectedDoc = approved;
                  final qrPayload =
                      '${ApiConfig.webOrigin}/verify.html?token=${selectedDoc.qrToken}';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => docsCtrl.selectPassDoc(null),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text(
                            'Pilih Pass Surat Lain',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            foregroundColor: AppTheme.navy900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(
                              color: AppTheme.navy900, width: 2),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Image.asset('assets/img/logo_untidar.png',
                                      width: 20,
                                      height: 20,
                                      errorBuilder: (_, __, ___) =>
                                          const Icon(Icons.school, size: 18)),
                                  const SizedBox(width: 6),
                                  const Text(
                                      'FAKULTAS TEKNIK UNIVERSITAS TIDAR',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(selectedDoc.regNumber,
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontFamily: 'monospace',
                                      color: AppTheme.textSecondary)),
                              const SizedBox(height: 8),
                              Text(selectedDoc.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.navy900)),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.sealGreenBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: AppTheme.sealGreenBorder),
                                ),
                                child: const Text(
                                    '✓ TERVERIFIKASI SAH FT UNTIDAR',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.sealGreen)),
                              ),
                              const SizedBox(height: 16),
                              GestureDetector(
                                onTap: () => _showQrModal(
                                    context, selectedDoc, qrPayload),
                                child: Container(
                                  width: 180,
                                  height: 180,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: AppTheme.borderLight),
                                  ),
                                  child: QrImageView(
                                    data: qrPayload,
                                    version: QrVersions.auto,
                                    size: 160,
                                    embeddedImage: const AssetImage(
                                        'assets/img/logo_untidar.png'),
                                    embeddedImageStyle:
                                        const QrEmbeddedImageStyle(
                                            size: Size(28, 28)),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                  'Token: ${selectedDoc.qrToken.length > 16 ? selectedDoc.qrToken.substring(0, 16) : selectedDoc.qrToken}...',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontFamily: 'monospace',
                                      color: AppTheme.textSecondary)),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(6),
                                  border:
                                      Border.all(color: AppTheme.borderLight),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Izin Ruang: ${selectedDoc.location}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 3),
                                    Text(
                                        'Waktu Izin: ${selectedDoc.eventDate} (${selectedDoc.eventTime})',
                                        style: const TextStyle(fontSize: 12)),
                                    const SizedBox(height: 3),
                                    Text(
                                        'Pemohon: ${selectedDoc.submitterName} (Ketua Pelaksana)',
                                        style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ),
                              if (selectedDoc.dispositionNote.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEFCE8),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: const Color(0xFFCA8A04)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                          'INSTRUKSI RESMI UNTUK SATPAM:',
                                          style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF854D0E),
                                              letterSpacing: 0.5)),
                                      const SizedBox(height: 3),
                                      Text('"${selectedDoc.dispositionNote}"',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontStyle: FontStyle.italic,
                                              color: Color(0xFF713F12),
                                              height: 1.4)),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: ElevatedButton.icon(
                                  onPressed: () => _showQrModal(
                                      context, selectedDoc, qrPayload),
                                  icon: const Icon(Icons.zoom_in, size: 18),
                                  label: const Text(
                                      'Perbesar Layar Penuh (Untuk Satpam)'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.navy900,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showQrModal(
      BuildContext context, LetterDocument doc, String qrPayload) {
    showDialog(
      context: context,
      barrierColor: const Color(0xEB0F172A),
      builder: (_) => _QrFullscreenModal(doc: doc, qrPayload: qrPayload),
    );
  }
}

class _QrFullscreenModal extends StatelessWidget {
  final LetterDocument doc;
  final String qrPayload;
  const _QrFullscreenModal({required this.doc, required this.qrPayload});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('IZIN RESMI DEKANAT FT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.sealGreen,
                        letterSpacing: 0.5)),
                const SizedBox(height: 6),
                Text(doc.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy900)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    size: 220,
                    embeddedImage:
                        const AssetImage('assets/img/logo_untidar.png'),
                    embeddedImageStyle:
                        const QrEmbeddedImageStyle(size: Size(36, 36)),
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: doc.qrToken));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Token disalin ke clipboard.')),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('UUID: ${doc.qrToken}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 10,
                            fontFamily: 'monospace',
                            color: AppTheme.textSecondary)),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pindai menggunakan kamera smartphone Satpam untuk memeriksa keabsahan izin dan instruksi pembukaan pintu gedung.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11, color: AppTheme.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.navy900,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    child: const Text('Tutup Tampilan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── TAB 4: SCAN & LOGBOOK (Layar Baca #3 dengan StateView + Pull-to-Refresh) ─

class ScanTab extends StatefulWidget {
  const ScanTab({super.key});

  @override
  State<ScanTab> createState() => _ScanTabState();
}

class _ScanTabState extends State<ScanTab> {
  int _activeMode = 0; // 0: Kamera Live, 1: Input Kode, 2: Logbook
  final MobileScannerController _cameraController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );
  final _manualCodeCtrl = TextEditingController();

  bool _torchOn = false;
  bool _isVerifying = false;
  bool _isRecordingLog = false;
  LetterDocument? _scanResult;
  bool _unknownTokenScanned = false;
  String? _verifyNetworkError;
  String? _lastRawScanned;

  @override
  void dispose() {
    _cameraController.dispose();
    _manualCodeCtrl.dispose();
    super.dispose();
  }

  void _resetScan() {
    setState(() {
      _lastRawScanned = null;
      _scanResult = null;
      _unknownTokenScanned = false;
      _verifyNetworkError = null;
    });
  }

  Future<void> _processScannedCode(String rawCode) async {
    final cleanInput = rawCode.trim();
    if (cleanInput.isEmpty || _isVerifying) return;

    setState(() {
      _isVerifying = true;
      _verifyNetworkError = null;
    });

    final outcome =
        await context.read<SecurityLogsController>().verifyQr(cleanInput);
    if (!mounted) return;

    setState(() {
      _isVerifying = false;
      _lastRawScanned = rawCode;
      _scanResult = outcome.document;
      _unknownTokenScanned = outcome.notFound;
      _verifyNetworkError = outcome.networkError;
    });

    if (outcome.networkError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.networkError!),
          backgroundColor: AppTheme.sealRed,
        ),
      );
    } else if (outcome.document != null) {
      final doc = outcome.document!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(doc.isApproved
              ? 'QR Valid: Surat resmi terverifikasi sah.'
              : 'QR terdeteksi, namun surat belum sah.'),
          backgroundColor:
              doc.isApproved ? AppTheme.sealGreen : AppTheme.sealAmber,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _recordSecurityAction(LetterDocument doc) async {
    if (_isRecordingLog) return;
    setState(() => _isRecordingLog = true);

    final user = context.read<AuthController>().user;
    final officer =
        user != null ? '${user.name} (Satpam FT)' : 'Petugas Satpam FT';
    final err = await context.read<SecurityLogsController>().recordScan(
          SecurityScanLog(
            docId: doc.id,
            title: doc.title,
            room: doc.location,
            scannedAt: DateTime.now(),
            isApproved: doc.isApproved,
            officerName: officer,
            actionTaken: 'Kunci Ruang Diserahkan dan Izin Diverifikasi',
          ),
        );
    if (!mounted) return;
    setState(() => _isRecordingLog = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            err ?? 'Pemeriksaan berhasil dicatat ke Logbook Server Satpam.'),
        backgroundColor: err != null ? AppTheme.sealRed : AppTheme.sealGreen,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final logsCtrl = context.watch<SecurityLogsController>();
    final logsCount = logsCtrl.currentLogs.length;

    return RefreshIndicator(
      onRefresh: () => logsCtrl.load(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.navy900,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0x2EFFFFFF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.security,
                          color: Colors.amber, size: 22),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pos Verifikasi QR FT UNTIDAR',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13)),
                          Text(
                              'Pemeriksaan keabsahan surat izin pembukaan gedung dan kelas',
                              style: TextStyle(
                                  color: Color(0xFFCBD5E1), fontSize: 10)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0x33FFC107),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x66FFC107)),
                      ),
                      child: Text(
                        auth.currentRole == 'satpam' ? 'SATPAM' : 'VERIFIKASI',
                        style: const TextStyle(
                          color: Colors.amber,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _modeButton(0, 'Kamera Live', Icons.camera_alt),
                    _modeButton(1, 'Input Kode', Icons.keyboard),
                    _modeButton(2, 'Logbook ($logsCount)', Icons.history),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_activeMode == 0) _buildCameraScanner(),
              if (_activeMode == 1) _buildManualInput(),
              if (_activeMode == 2)
                StateView<List<SecurityScanLog>>(
                  state: logsCtrl.state,
                  onRetry: () => logsCtrl.load(),
                  emptyIcon: Icons.history,
                  isEmpty: (logs) => logs.isEmpty,
                  emptyTitle: 'Belum ada riwayat pemeriksaan Satpam.',
                  emptySubtitle:
                      'Tarik ke bawah untuk memuat ulang logbook dari server.',
                  builder: _buildLogbookList,
                ),
              if (_activeMode != 2) ...[
                if (_isVerifying) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ] else if (_verifyNetworkError != null) ...[
                  const SizedBox(height: 16),
                  _buildNetworkErrorCard(_verifyNetworkError!),
                ] else if (_scanResult != null) ...[
                  const SizedBox(height: 16),
                  _buildResultCard(_scanResult!, auth.currentRole == 'satpam'),
                ] else if (_unknownTokenScanned) ...[
                  const SizedBox(height: 16),
                  _buildUnknownCard(),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeButton(int mode, String label, IconData icon) {
    final active = _activeMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeMode = mode),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: active ? Border.all(color: AppTheme.borderLight) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 14,
                  color: active ? AppTheme.navy900 : AppTheme.textSecondary),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? AppTheme.navy900 : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraScanner() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                height: 280,
                width: double.infinity,
                child: MobileScanner(
                  controller: _cameraController,
                  errorBuilder: (context, error) {
                    return Container(
                      color: const Color(0xFF0F172A),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.videocam_off_outlined,
                              size: 40, color: Color(0xFF94A3B8)),
                          const SizedBox(height: 8),
                          const Text('Kamera Belum Dapat Diaktifkan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          const Text(
                              'Pastikan izin kamera diaktifkan di pengaturan perangkat, atau gunakan tab Input Kode.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Color(0xFFCBD5E1), fontSize: 11)),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 44,
                            child: ElevatedButton.icon(
                              onPressed: () => setState(() => _activeMode = 1),
                              icon: const Icon(Icons.keyboard, size: 16),
                              label: const Text('Buka Input Kode Manual',
                                  style: TextStyle(fontSize: 12)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.untidarBlue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  onDetect: (capture) {
                    final barcodes = capture.barcodes;
                    if (barcodes.isNotEmpty) {
                      final raw = barcodes.first.rawValue;
                      if (raw != null && raw != _lastRawScanned) {
                        _processScannedCode(raw);
                      }
                    }
                  },
                ),
              ),
              IgnorePointer(
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.amber, width: 2.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          'BIDIK QR SURAT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Colors.amber.shade200,
                            backgroundColor: Colors.black54,
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        color: Colors.black54,
                        child: const Text('Arahkan ke QR Surat/HP',
                            style:
                                TextStyle(fontSize: 10, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _torchOn ? Icons.flash_on : Icons.flash_off,
                        color: _torchOn ? Colors.amber : Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Nyalakan/Matikan Senter',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () {
                        _cameraController.toggleTorch();
                        setState(() => _torchOn = !_torchOn);
                      },
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.flip_camera_ios,
                          color: Colors.white, size: 20),
                      tooltip: 'Ganti Kamera Depan/Belakang',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => _cameraController.switchCamera(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFFF8FAFC),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 15, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Pindai QR fisik di kertas atau layar HP pemohon.',
                    style:
                        TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                  ),
                ),
                if (_scanResult != null ||
                    _unknownTokenScanned ||
                    _verifyNetworkError != null)
                  TextButton.icon(
                    onPressed: _resetScan,
                    icon: const Icon(Icons.refresh, size: 15),
                    label: const Text('Pindai Ulang',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualInput() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderStrong),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified_outlined,
                    size: 18, color: AppTheme.navy900),
                SizedBox(width: 6),
                Text('Verifikasi Token / Nomor Surat',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy900)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Tempel atau ketik kode UUID QR, tautan verifikasi, atau nomor registrasi surat.',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manualCodeCtrl,
              decoration: InputDecoration(
                hintText: 'Contoh: 7e4b2d19-8663-4871-9f93-c4083a48e89f',
                filled: true,
                fillColor: Colors.white,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.paste, size: 18),
                  tooltip: 'Tempel dari clipboard',
                  onPressed: () async {
                    final clip = await Clipboard.getData(Clipboard.kTextPlain);
                    if (clip?.text != null) {
                      _manualCodeCtrl.text = clip!.text!;
                    }
                  },
                ),
              ),
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: _isVerifying
                    ? null
                    : () => _processScannedCode(_manualCodeCtrl.text),
                icon: const Icon(Icons.qr_code_scanner, size: 16),
                label: Text(
                    _isVerifying ? 'Memverifikasi...' : 'Verifikasi Dokumen',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sealGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogbookList(List<SecurityScanLog> logs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: Text('LOG PEMERIKSAAN SATPAM:',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.5)),
        ),
        ...logs.map((log) {
          final local = log.scannedAt.toLocal();
          final timeStr =
              '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} WIB';
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: log.isApproved
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    log.isApproved ? Icons.check_circle : Icons.cancel,
                    size: 16,
                    color: log.isApproved
                        ? AppTheme.sealGreen
                        : const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(log.docId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.navy900)),
                          ),
                          const SizedBox(width: 8),
                          Text(timeStr,
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(log.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.meeting_room,
                              size: 12, color: AppTheme.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(log.room,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${log.officerName}: ${log.actionTaken}',
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.sealGreen),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildResultCard(LetterDocument doc, bool isSatpam) {
    final isRevoked = doc.status == 'dicabut';
    final isExpired =
        ScheduleValidator.isDocumentExpired(doc.status, doc.eventDate);
    final ok = doc.isApproved && !isExpired && !isRevoked;

    final Color cardBg = ok
        ? const Color(0xFFF0FDF4)
        : (isRevoked ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB));
    final Color cardBorder = ok
        ? const Color(0xFF86EFAC)
        : (isRevoked ? const Color(0xFFFECACA) : const Color(0xFFFDE68A));
    final Color accentColor = ok
        ? AppTheme.sealGreen
        : (isRevoked ? AppTheme.sealRed : const Color(0xFFD97706));
    final IconData statusIcon = ok
        ? Icons.verified
        : (isRevoked ? Icons.cancel : Icons.warning_amber_rounded);
    final String headline = ok
        ? 'SURAT RESMI & SAH (IZIN DISETUJUI)'
        : (isRevoked
            ? 'IZIN & QR CODE DICABUT / DIBATALKAN'
            : (isExpired
                ? 'IZIN SAH — MASA KEGIATAN KEDALUWARSA'
                : 'DOKUMEN BELUM SAH / BELUM DISELESAIKAN'));
    final String subtitle = ok
        ? 'Petugas Satpam berwenang membuka ruangan sesuai jadwal'
        : (isRevoked
            ? 'Izin telah dibatalkan oleh pihak berwenang. Jangan membuka ruangan.'
            : (isExpired
                ? 'Tanggal kegiatan telah berlalu. Izin ruangan sudah berakhir.'
                : 'Jangan membuka gedung sebelum surat disahkan'));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: cardBorder,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                statusIcon,
                color: accentColor,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: ok
                            ? AppTheme.sealGreen
                            : (isRevoked
                                ? AppTheme.sealRed
                                : const Color(0xFFB45309)),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                          fontSize: 10, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Text(doc.title,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navy900)),
          const SizedBox(height: 8),
          _infoRow(Icons.meeting_room, 'Ruang / Gedung', doc.location,
              highlight: true),
          const SizedBox(height: 4),
          _infoRow(Icons.calendar_today, 'Waktu Kegiatan',
              '${doc.eventDate} (${doc.eventTime})'),
          const SizedBox(height: 4),
          _infoRow(Icons.person, 'Penanggung Jawab',
              '${doc.submitterName} (${doc.contactPerson})'),
          if (doc.dispositionNote.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.assignment_turned_in,
                          size: 14, color: Color(0xFF92400E)),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text('Instruksi Disposisi Wakil Dekan I FT:',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF92400E))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"${doc.dispositionNote}"',
                    style: const TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFF78350F),
                        height: 1.35),
                  ),
                ],
              ),
            ),
          ],
          if (ok && isSatpam) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed:
                    _isRecordingLog ? null : () => _recordSecurityAction(doc),
                icon: const Icon(Icons.key, size: 16),
                label: Text(
                    _isRecordingLog
                        ? 'Menyimpan...'
                        : 'Serahkan Kunci & Catat Pemeriksaan',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sealGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNetworkErrorCard(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.sealAmberBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.sealAmberBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off, color: AppTheme.sealAmber, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnknownCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: const Row(
        children: [
          Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 24),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('KODE QR TIDAK TERDAFTAR',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF991B1B))),
                SizedBox(height: 2),
                Text(
                  'Token QR ini tidak ditemukan dalam arsip resmi pengesahan FT UNTIDAR. Waspada pemalsuan izin.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF7F1D1D)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String val,
      {bool highlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon,
            size: 14,
            color: highlight ? AppTheme.navy900 : AppTheme.textSecondary),
        const SizedBox(width: 6),
        SizedBox(
          width: 110,
          child: Text('$label:',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                  color: AppTheme.textSecondary)),
        ),
        Expanded(
          child: Text(
            val,
            style: TextStyle(
              fontSize: 11,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight ? AppTheme.navy900 : AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
