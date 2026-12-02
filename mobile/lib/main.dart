import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:device_preview/device_preview.dart';
import 'package:device_preview/presets.dart';
import 'theme/app_theme.dart';
import 'models/letter_document.dart';
import 'services/api_service.dart';
import 'services/local_store.dart';
import 'screens/login_screen.dart';
import 'screens/review_screen.dart';
import 'screens/submit_screen.dart';

void main() {
  if (!kReleaseMode) {
    DevicePreviewBindingMixin.latchConfiguration(
      initialSimulation: DevicePresets.iPhone16.resolve(),
    );
    DevicePreview.enable();
  }
  runApp(const ValidInMobileApp());
}

class ValidInMobileApp extends StatefulWidget {
  const ValidInMobileApp({super.key});

  @override
  State<ValidInMobileApp> createState() => _ValidInMobileAppState();
}

class _ValidInMobileAppState extends State<ValidInMobileApp> {
  final LocalStore _store = LocalStore();

  @override
  void initState() {
    super.initState();
    _store.addListener(_onChanged);
    _store.init();
  }

  @override
  void dispose() {
    _store.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ValidIn FT UNTIDAR - Layanan Surat & Verifikasi QR',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _store.canEnterShell
          ? MainShell(store: _store)
          : LoginScreen(store: _store),
    );
  }
}

// ── Main Shell ───────────────────────────────────────────────────────────────

class MainShell extends StatefulWidget {
  final LocalStore store;
  const MainShell({super.key, required this.store});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.store.currentRole == 'satpam' ? 3 : 0;
  }

  void _switchTab(int i) => setState(() => _tabIndex = i);

  void _showAccountModal() {
    final profile = widget.store.getProfile(widget.store.currentRole);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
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
                        widget.store.isGuestMode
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
                            widget.store.isApiConnected
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_off_outlined,
                            size: 16,
                            color: widget.store.isApiConnected
                                ? AppTheme.sealGreen
                                : AppTheme.sealAmber,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.store.isApiConnected
                                  ? 'Terhubung ke ${ApiService.webOrigin}'
                                  : 'Menggunakan cache lokal (offline)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: widget.store.isApiConnected
                                    ? AppTheme.sealGreen
                                    : AppTheme.sealAmber,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
                            await widget.store.logout();
                          },
                          icon: Icon(
                            widget.store.isGuestMode
                                ? Icons.login
                                : Icons.logout,
                            size: 16,
                          ),
                          label: Text(widget.store.isGuestMode
                              ? 'Masuk Akun'
                              : 'Keluar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.store.isGuestMode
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

  @override
  Widget build(BuildContext context) {
    final profile = widget.store.getProfile(widget.store.currentRole);
    final guestOnly = widget.store.isGuestMode;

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
              itemBuilder: (context) => [
                const PopupMenuItem(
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
                const PopupMenuItem(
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
                const PopupMenuItem(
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
                const PopupMenuItem(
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
                const PopupMenuDivider(height: 1),
                const PopupMenuItem(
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
                const PopupMenuItem(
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
          ? ScanTab(store: widget.store)
          : IndexedStack(
              index: _tabIndex,
              children: [
                HomeTab(store: widget.store, onNavigate: _switchTab),
                SubmitScreen(
                  store: widget.store,
                  onSubmitted: () => _switchTab(0),
                  isTab: true,
                ),
                PassQrTab(store: widget.store),
                ScanTab(store: widget.store),
              ],
            ),
      bottomNavigationBar: guestOnly
          ? null
          : BottomNavigationBar(
              currentIndex: _tabIndex,
              onTap: _switchTab,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.description_outlined),
                  activeIcon: Icon(Icons.description),
                  label: 'Surat',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.add_circle_outline),
                  activeIcon: Icon(Icons.add_circle),
                  label: 'Ajukan',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.shield_outlined),
                  activeIcon: Icon(Icons.shield),
                  label: 'Pass QR',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.qr_code_scanner),
                  activeIcon: Icon(Icons.qr_code_scanner),
                  label: 'Scan',
                ),
              ],
            ),
    );
  }
}

// ── TAB 1: HOME (Daftar Surat & Tracking) ───────────────────────────────────

class HomeTab extends StatefulWidget {
  final LocalStore store;
  final void Function(int) onNavigate;
  const HomeTab({super.key, required this.store, required this.onNavigate});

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

  List<LetterDocument> get _filtered {
    var docs = widget.store.getDocs().toList();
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

  @override
  Widget build(BuildContext context) {
    final all = widget.store.getDocs();
    final countAll = all.length;
    final countActive = all
        .where((d) => d.status != 'disetujui' && d.status != 'ditolak')
        .length;
    final countApproved = all.where((d) => d.status == 'disetujui').length;
    final profile = widget.store.getProfile(widget.store.currentRole);
    final canCreate = widget.store.currentRole == 'sekretaris' ||
        widget.store.currentRole == 'ketua_pelaksana';

    return RefreshIndicator(
      onRefresh: () async {
        await widget.store.syncWithApi();
        if (mounted) setState(() {});
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
            children: [
              if (!widget.store.isApiConnected && !widget.store.isSyncing)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.sealAmberBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.sealAmberBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off,
                          size: 18, color: AppTheme.sealAmber),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Menampilkan cache lokal. Tarik ke bawah atau muat ulang untuk sinkron ke server.',
                          style: TextStyle(
                              fontSize: 11, color: Color(0xFF92400E)),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.store.syncWithApi(),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 36),
                        ),
                        child: const Text('Muat Ulang',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),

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

              if (widget.store.isSyncing && all.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_filtered.isEmpty)
                _emptyState()
              else
                ..._filtered.map((doc) => _LetterCard(
                      doc: doc,
                      store: widget.store,
                      onOpenPass: () {
                        widget.store.selectPassDoc(doc.id);
                        widget.onNavigate(2);
                      },
                      onChanged: () => setState(() {}),
                    )),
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

  Widget _emptyState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          children: [
            const Icon(Icons.inbox_outlined,
                size: 36, color: AppTheme.textSecondary),
            const SizedBox(height: 8),
            Text(
              _query.isNotEmpty
                  ? 'Tidak ditemukan surat dengan kata kunci "$_query".'
                  : 'Tidak ada dokumen dalam kategori ini.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Letter Card ──────────────────────────────────────────────────────────────

class _LetterCard extends StatelessWidget {
  final LetterDocument doc;
  final LocalStore store;
  final VoidCallback onOpenPass;
  final VoidCallback onChanged;
  const _LetterCard({
    required this.doc,
    required this.store,
    required this.onOpenPass,
    required this.onChanged,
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
              final res = await store.deleteDocRemoteOrLocal(doc.id);
              if (!ctx.mounted || !context.mounted) return;
              Navigator.pop(ctx);
              if (!res.isOk) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text(res.errorMessage ?? 'Gagal menghapus surat.'),
                    backgroundColor: AppTheme.sealRed,
                  ),
                );
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content:
                        Text('Berkas surat ${doc.regNumber} berhasil dihapus.')),
              );
              onChanged();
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
    final canDelete = !doc.isApproved &&
        (store.currentRole == 'sekretaris' ||
            store.currentRole == 'ketua_pelaksana');

    final s1 = doc.secretaryApproval != null ? 'done' : 'waiting';
    final s2 = doc.pelaksanaApproval != null
        ? 'done'
        : (doc.secretaryApproval != null ? 'active' : 'waiting');
    final s3 = doc.ketuaApproval != null
        ? 'done'
        : (doc.pelaksanaApproval != null ? 'active' : 'waiting');
    final s4 = doc.pembinaApproval != null
        ? 'done'
        : (doc.ketuaApproval != null ? 'active' : 'waiting');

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
                              : (doc.pelaksanaApproval != null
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
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReviewScreen(
                              doc: doc,
                              store: store,
                            ),
                          ),
                        );
                        onChanged();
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
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ReviewScreen(
                                    doc: doc,
                                    store: store,
                                  ),
                                ),
                              );
                              onChanged();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.navy900,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Periksa Alur',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                  ),
                ),
                if (canDelete) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () => _confirmDelete(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      child: const Icon(Icons.delete_outline,
                          size: 18, color: Color(0xFFDC2626)),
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
      children: [
        Icon(icon, size: 13, color: AppTheme.textSecondary),
        const SizedBox(width: 5),
        Expanded(
          child: Text(text,
              style:
                  const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ),
      ],
    );
  }
}

// ── Stepper ──────────────────────────────────────────────────────────────────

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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('ALUR PENGESAHAN BERJENJANG',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textSecondary,
                      letterSpacing: 0.5)),
              Text(
                  isComplete
                      ? 'Selesai ${stages.length}/${stages.length}'
                      : 'Dalam Proses',
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          ...stages
              .asMap()
              .entries
              .map((e) => _StepRow(index: e.key + 1, data: e.value)),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int index;
  final _StepData data;
  const _StepRow({required this.index, required this.data});

  @override
  Widget build(BuildContext context) {
    Color bgColor, borderColor, textColor;
    String indicator;

    switch (data.state) {
      case 'done':
        bgColor = const Color(0xFFECFDF5);
        borderColor = const Color(0xFF15803D);
        textColor = const Color(0xFF15803D);
        indicator = '✓';
        break;
      case 'active':
        bgColor = const Color(0xFFEFF6FF);
        borderColor = const Color(0xFF2563EB);
        textColor = const Color(0xFF2563EB);
        indicator = '$index';
        break;
      default:
        bgColor = const Color(0xFFF4F4F5);
        borderColor = const Color(0xFFD4D4D8);
        textColor = AppTheme.textSecondary;
        indicator = '$index';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(indicator,
                style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: textColor)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                text: data.label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary),
                children: data.sub.isNotEmpty
                    ? [
                        TextSpan(
                            text: ' ${data.sub}',
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w400,
                                color: AppTheme.textSecondary))
                      ]
                    : [],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DispositionCard extends StatelessWidget {
  final String text;
  const _DispositionCard(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFCA8A04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('DISPOSISI RESMI PEJABAT:',
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF854D0E),
                  letterSpacing: 0.5)),
          const SizedBox(height: 4),
          Text('"$text"',
              style: const TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF713F12),
                  height: 1.4)),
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
    if (status == 'disetujui') {
      return _badge('✓ Disahkan Wadek', AppTheme.sealGreen,
          AppTheme.sealGreenBg, AppTheme.sealGreenBorder);
    } else if (status == 'revisi' || status == 'perlu_revisi') {
      return _badge('⚠ Perlu Revisi', AppTheme.sealAmber, AppTheme.sealAmberBg,
          AppTheme.sealAmberBorder);
    }
    return _badge('● Menunggu', const Color(0xFF2563EB),
        const Color(0xFFEFF6FF), const Color(0xFFBFDBFE));
  }

  Widget _badge(String label, Color text, Color bg, Color border) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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

// ── TAB 3: PASS QR ───────────────────────────────────────────────────────────

class PassQrTab extends StatelessWidget {
  final LocalStore store;
  const PassQrTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final approvedDocs = store.getDocs().where((d) => d.isApproved).toList();
    if (approvedDocs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined,
                      size: 44, color: AppTheme.textSecondary),
                  SizedBox(height: 12),
                  Text(
                    'Belum Ada Pass QR Sah',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy900,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Pass QR resmi hanya diterbitkan setelah surat memperoleh disposisi dan pengesahan dari Wakil Dekan I FT UNTIDAR.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final selectedId = store.selectedPassDocId;
    final approved = approvedDocs.firstWhere(
      (d) => d.id == selectedId,
      orElse: () => approvedDocs.first,
    );
    final qrPayload = '${ApiService.webOrigin}/verify.html?token=${approved.qrToken}';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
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
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            if (approvedDocs.length > 1) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: approved.id,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Pilih Surat Disahkan',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: approvedDocs
                    .map((d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            '${d.regNumber} (${d.title})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ))
                    .toList(),
                onChanged: (id) {
                  if (id != null) store.selectPassDoc(id);
                },
              ),
            ],
            const SizedBox(height: 14),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: const BorderSide(color: AppTheme.navy900, width: 2),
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
                        const Text('FAKULTAS TEKNIK UNIVERSITAS TIDAR',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(approved.regNumber,
                        style: const TextStyle(
                            fontSize: 10,
                            fontFamily: 'monospace',
                            color: AppTheme.textSecondary)),
                    const SizedBox(height: 8),
                    Text(approved.title,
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
                        border: Border.all(color: AppTheme.sealGreenBorder),
                      ),
                      child: const Text('✓ TERVERIFIKASI SAH DEKANAT FT',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.sealGreen)),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () => _showQrModal(context, approved, qrPayload),
                      child: Container(
                        width: 180,
                        height: 180,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: QrImageView(
                          data: qrPayload,
                          version: QrVersions.auto,
                          size: 160,
                          embeddedImage:
                              const AssetImage('assets/img/logo_untidar.png'),
                          embeddedImageStyle:
                              const QrEmbeddedImageStyle(size: Size(28, 28)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        'Token: ${approved.qrToken.length > 16 ? approved.qrToken.substring(0, 16) : approved.qrToken}...',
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
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Izin Ruang: ${approved.location}',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(
                              'Waktu Izin: ${approved.eventDate} (${approved.eventTime})',
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 3),
                          Text(
                              'Pemohon: ${approved.submitterName} (Ketua Pelaksana)',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    if (approved.dispositionNote.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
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
                            const Text('INSTRUKSI RESMI UNTUK SATPAM:',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF854D0E),
                                    letterSpacing: 0.5)),
                            const SizedBox(height: 3),
                            Text('"${approved.dispositionNote}"',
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
                        onPressed: () =>
                            _showQrModal(context, approved, qrPayload),
                        icon: const Icon(Icons.zoom_in, size: 18),
                        label: const Text('Perbesar Layar Penuh (Untuk Satpam)'),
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
                      const SnackBar(content: Text('Token disalin ke clipboard.')),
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

// ── TAB 4: SCAN (PETUGAS KEAMANAN / VERIFIKASI PUBLIK) ───────────────────────

class ScanTab extends StatefulWidget {
  final LocalStore store;
  const ScanTab({super.key, required this.store});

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
  LetterDocument? _scanResult;
  bool _unknownTokenScanned = false;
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
    });
  }

  Future<void> _processScannedCode(String rawCode) async {
    final cleanInput = rawCode.trim();
    if (cleanInput.isEmpty) return;

    setState(() => _isVerifying = true);
    final doc = await widget.store.verifyQrToken(cleanInput);
    if (!mounted) return;

    setState(() {
      _isVerifying = false;
      _lastRawScanned = rawCode;
      _scanResult = doc;
      _unknownTokenScanned = (doc == null);
    });

    if (doc != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(doc.isApproved
              ? 'QR Valid: Surat resmi disahkan Wadek FT.'
              : 'QR terdeteksi, namun surat belum sah.'),
          backgroundColor:
              doc.isApproved ? AppTheme.sealGreen : AppTheme.sealAmber,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _recordSecurityAction(LetterDocument doc) async {
    final user = widget.store.currentUser;
    final officer = user != null
        ? '${user.name} (Satpam FT)'
        : 'Petugas Satpam FT';
    final now = DateTime.now();
    final synced = await widget.store.addSecurityLog(
      SecurityScanLog(
        docId: doc.id,
        title: doc.title,
        room: doc.location,
        scannedAt: now,
        isApproved: doc.isApproved,
        officerName: officer,
        actionTaken: 'Kunci Ruang Diserahkan dan Izin Diverifikasi',
      ),
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(synced
            ? 'Pemeriksaan dicatat ke Logbook Server Satpam.'
            : 'Pemeriksaan dicatat ke Logbook lokal perangkat.'),
        backgroundColor: AppTheme.sealGreen,
        duration: const Duration(seconds: 3),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.store.getSecurityLogs();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ListView(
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFC107),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0x66FFC107)),
                    ),
                    child: Text(
                      widget.store.currentRole == 'satpam'
                          ? 'SATPAM'
                          : 'VERIFIKASI',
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
                  _modeButton(2, 'Logbook (${logs.length})', Icons.history),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_activeMode == 0) _buildCameraScanner(),
            if (_activeMode == 1) _buildManualInput(),
            if (_activeMode == 2) _buildLogbook(logs),

            if (_isVerifying) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ] else if (_scanResult != null) ...[
              const SizedBox(height: 16),
              _buildResultCard(_scanResult!),
            ] else if (_unknownTokenScanned) ...[
              const SizedBox(height: 16),
              _buildUnknownCard(),
            ],
          ],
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
            boxShadow: active
                ? [
                    const BoxShadow(
                        color: Color(0x0F000000),
                        blurRadius: 4,
                        offset: Offset(0, 1))
                  ]
                : null,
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
                if (_scanResult != null || _unknownTokenScanned)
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
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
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
                label: const Text('Verifikasi Dokumen',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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

  Widget _buildLogbook(List<SecurityScanLog> logs) {
    if (logs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: const Text('Belum ada riwayat pemindaian.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      );
    }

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
                          Text(log.docId,
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navy900)),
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

  Widget _buildResultCard(LetterDocument doc) {
    final ok = doc.isApproved;
    final isSatpam = widget.store.currentRole == 'satpam';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: ok ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.verified : Icons.warning_amber_rounded,
                color: ok ? AppTheme.sealGreen : const Color(0xFFD97706),
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ok
                          ? 'SURAT RESMI & SAH (IZIN DISETUJUI)'
                          : 'DOKUMEN BELUM SAH / BELUM DISELESAIKAN',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color:
                            ok ? AppTheme.sealGreen : const Color(0xFFB45309),
                      ),
                    ),
                    Text(
                      ok
                          ? 'Petugas Satpam berwenang membuka ruangan sesuai jadwal'
                          : 'Jangan membuka gedung sebelum ada disposisi resmi Wadek',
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
                      Text('Instruksi Disposisi Wakil Dekan I FT:',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF92400E))),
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
                onPressed: () => _recordSecurityAction(doc),
                icon: const Icon(Icons.key, size: 16),
                label: const Text('Serahkan Kunci & Catat Pemeriksaan',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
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
