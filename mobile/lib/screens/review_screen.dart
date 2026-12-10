import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/api_config.dart';
import '../data/models.dart';
import '../state/auth_controller.dart';
import '../state/documents_controller.dart';
import '../theme/app_theme.dart';
import '../utils/identity_validator.dart';
import '../utils/phone_utils.dart';
import '../utils/schedule_validator.dart';

class ReviewScreen extends StatefulWidget {
  final LetterDocument doc;

  const ReviewScreen({super.key, required this.doc});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late LetterDocument _doc;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _doc = widget.doc;
  }

  String _currentIndonesianDate() {
    final now = DateTime.now();
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ];
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  Future<void> _handleAction(
    Future<ActionFeedback<LetterDocument>> Function() run,
    String successMessage, {
    Color snackColor = AppTheme.sealGreen,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await run();
    if (!mounted) return;
    setState(() => _busy = false);

    if (!res.isOk || res.data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(res.errorMessage ?? 'Gagal memproses tindakan di server.'),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      if (!context.read<AuthController>().loggedIn) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
      return;
    }
    setState(() => _doc = res.data!);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(successMessage), backgroundColor: snackColor),
    );
  }

  String? _guardStageAction(String action) {
    final auth = context.read<AuthController>();
    final user = auth.user;
    if (!auth.loggedIn || user == null) {
      return 'Sesi pengguna tidak aktif. Silakan masuk terlebih dahulu.';
    }
    final role = auth.currentRole;
    final status = _doc.status == 'perlu_revisi' ? 'revisi' : _doc.status;
    final isExpired =
        ScheduleValidator.isDocumentExpired(_doc.status, _doc.eventDate);
    if ((status == 'disetujui' || status == 'dicabut' || isExpired) &&
        !['delete', 'edit', 'edit:reset', 'revoke'].contains(action)) {
      return 'Proteksi status final: Surat berstatus ${isExpired ? "Kedaluwarsa" : (status == "dicabut" ? "Dicabut" : "Telah Disahkan")} terkunci permanen.';
    }

    String? validateApproveContent() {
      final regCheck = ScheduleValidator.validateOfficialRegNumber(
        _doc.regNumber,
        letterDate: _doc.createdAt,
      );
      if (!regCheck.ok) {
        return 'Validasi Surat Ditolak sebelum TTD: ${regCheck.message}';
      }
      final scheduleGuard = ScheduleValidator.validateEventSchedule(
        _doc.eventDate,
        _doc.eventTime,
        letterDate: _doc.createdAt,
      );
      if (!scheduleGuard.ok) {
        return 'Validasi Jadwal Ditolak sebelum TTD: ${scheduleGuard.message} Harap edit atau kembalikan surat untuk revisi.';
      }
      final formalGuard = ScheduleValidator.validateFormalLetterFields(
        title: _doc.title,
        eventName: _doc.eventName,
        destination: _doc.destination,
        location: _doc.location,
        borrowedItems: _doc.borrowedItems,
      );
      if (!formalGuard.ok) {
        return 'Validasi Konten Resmi Ditolak sebelum TTD: ${formalGuard.message} Harap edit atau kembalikan surat untuk revisi.';
      }
      return null;
    }

    switch (action) {
      case 'approve:sekretaris':
        if (role != 'sekretaris') {
          return 'Akses ditolak: Hanya Sekretaris Panitia yang dapat memaraf tahap ini.';
        }
        final secCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: 'sekretaris',
        );
        if (!secCheck.ok) {
          return secCheck.message;
        }
        if (status != 'menunggu_sekretaris' || _doc.secretaryApproval != null) {
          return 'Tahap Paraf Sekretaris sudah selesai atau surat sudah berpindah tahap.';
        }
        return validateApproveContent();
      case 'approve:ketua_pelaksana':
        if (role != 'ketua_pelaksana') {
          return 'Akses ditolak: Hanya Ketua Pelaksana yang berhak menandatangani tahap ini.';
        }
        if (_doc.secretaryApproval == null) {
          return 'Alur ditolak: Surat belum diparaf Sekretaris Panitia.';
        }
        final pelCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: 'ketua_pelaksana',
        );
        if (!pelCheck.ok) {
          return pelCheck.message;
        }
        if (status != 'menunggu_pelaksana' || _doc.pelaksanaApproval != null) {
          return 'Surat tidak berada pada tahap Ketua Pelaksana atau sudah ditandatangani.';
        }
        return validateApproveContent();
      case 'approve:ketua_himatif':
        if (role != 'ketua_himatif') {
          return 'Akses ditolak: Hanya Ketua HIMATIF yang berhak memaraf tahap ini.';
        }
        if (!_doc.requiresKetua) {
          return 'Surat ini tidak menggunakan penandatangan Ketua HIMATIF.';
        }
        if (_doc.pelaksanaApproval == null) {
          return 'Alur ditolak: Tahap Ketua Pelaksana belum selesai.';
        }
        final ketCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: 'ketua_himatif',
        );
        if (!ketCheck.ok) {
          return ketCheck.message;
        }
        if (status != 'menunggu_ketua' || _doc.ketuaApproval != null) {
          return 'Surat tidak berada pada tahap Ketua HIMATIF atau sudah ditandatangani.';
        }
        return validateApproveContent();
      case 'approve:wadek':
        if (role != 'wadek') {
          return 'Akses ditolak: Hanya Wakil Dekan FT yang berhak memberi disposisi akhir.';
        }
        if (!_doc.requiresPembina) {
          return 'Surat ini tidak memerlukan pengesahan Wakil Dekan FT.';
        }
        if (_doc.pelaksanaApproval == null ||
            (_doc.requiresKetua && _doc.ketuaApproval == null)) {
          return 'Alur ditolak: Tahap persetujuan sebelumnya belum selesai.';
        }
        final wadCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: 'wadek',
        );
        if (!wadCheck.ok) {
          return wadCheck.message;
        }
        if (status != 'menunggu_pembina' || _doc.pembinaApproval != null) {
          return 'Surat tidak berada pada tahap disposisi Wakil Dekan FT atau sudah disahkan.';
        }
        return validateApproveContent();
      case 'reject':
        final expected = <String, String>{
          'ketua_pelaksana': 'menunggu_pelaksana',
          'ketua_himatif': 'menunggu_ketua',
          'wadek': 'menunggu_pembina',
        }[role];
        if (expected == null || status != expected) {
          return 'Aksi ditolak: Tahap aktif surat tidak sesuai wewenang peninjauan akun Anda.';
        }
        final rejectIdCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: role,
        );
        if (!rejectIdCheck.ok) {
          return rejectIdCheck.message;
        }
        return null;
      case 'edit':
      case 'edit:reset':
        if (role != 'sekretaris') {
          return 'Akses ditolak: Hanya Sekretaris Panitia yang berhak menyunting draf surat.';
        }
        final editIdCheck = IdentityValidator.checkExactSignerIdentity(
          doc: _doc,
          user: user,
          roleOverride: 'sekretaris',
        );
        if (!editIdCheck.ok) {
          return editIdCheck.message;
        }
        final hasAnySignature = _doc.secretaryApproval != null ||
            _doc.pelaksanaApproval != null ||
            _doc.ketuaApproval != null ||
            _doc.pembinaApproval != null;
        if (action == 'edit' &&
            status != 'revisi' &&
            (hasAnySignature || status != 'menunggu_sekretaris')) {
          return 'Immutability pasca-TTD: Surat sudah diparaf/disahkan sehingga terkunci. Ulangi alur (reset TTD) jika ingin mengubah isinya.';
        }
        return null;
      case 'delete':
        final docSecNim =
            IdentityValidator.normalizeIdNumber(_doc.secretaryNim);
        final docSecName =
            IdentityValidator.normalizeName(_doc.secretaryName);
        final activeNim = IdentityValidator.normalizeIdNumber(user.idNum);
        final activeName = IdentityValidator.normalizeName(user.name);
        final registeredSecs = IdentityValidator.officialsForRole('sekretaris');
        final matchedRegSec = registeredSecs.cast<AuthorityOfficial?>().firstWhere(
              (o) =>
                  o != null &&
                  ((docSecNim.isNotEmpty &&
                          IdentityValidator.normalizeIdNumber(o.idNum) ==
                              docSecNim) ||
                      (docSecName.isNotEmpty &&
                          IdentityValidator.normalizeName(o.name) ==
                              docSecName)),
              orElse: () => null,
            );
        final ownerDisplay = _doc.secretaryName.trim().isNotEmpty
            ? _doc.secretaryName.trim()
            : 'akun lain';
        if (role != 'sekretaris') {
          return 'Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik $ownerDisplay.';
        }
        if (matchedRegSec != null &&
            (IdentityValidator.normalizeIdNumber(matchedRegSec.idNum) !=
                    activeNim ||
                IdentityValidator.normalizeName(matchedRegSec.name) !=
                    activeName)) {
          return 'Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${matchedRegSec.name}.';
        }
        return null;
      default:
        return 'Aksi tidak dikenali.';
    }
  }

  void _showGuardError(String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text(
          'Gagal Menandatangani',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppTheme.sealRed,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 12, height: 1.45),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.navy900,
              foregroundColor: Colors.white,
            ),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _signAsSekretaris() async {
    final guardErr = _guardStageAction('approve:sekretaris');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    final user = context.read<AuthController>().user;
    final docsCtrl = context.read<DocumentsController>();
    final localUpdated = _doc.copyWith(
      secretaryApproval: ApprovalStage(
        by: user?.name.isNotEmpty == true ? user!.name : _doc.secretaryName,
        npmOrNip:
            user?.idNum.isNotEmpty == true ? user!.idNum : _doc.secretaryNim,
        at: _currentIndonesianDate(),
      ),
      status: 'menunggu_pelaksana',
      revisionNotes: '',
    );
    await _handleAction(
      () => docsCtrl.approve(localUpdated, 'sekretaris'),
      'Paraf Sekretaris berhasil dibubuhkan.',
    );
  }

  Future<void> _signAsPelaksana() async {
    final guardErr = _guardStageAction('approve:ketua_pelaksana');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    final user = context.read<AuthController>().user;
    final docsCtrl = context.read<DocumentsController>();
    final nextStatus = (!_doc.requiresKetua && !_doc.requiresPembina)
        ? 'disetujui'
        : (!_doc.requiresKetua ? 'menunggu_pembina' : 'menunggu_ketua');
    final localUpdated = _doc.copyWith(
      pelaksanaApproval: ApprovalStage(
        by: user?.name.isNotEmpty == true ? user!.name : _doc.submitterName,
        npmOrNip:
            user?.idNum.isNotEmpty == true ? user!.idNum : _doc.submitterNim,
        at: _currentIndonesianDate(),
      ),
      status: nextStatus,
    );
    await _handleAction(
      () => docsCtrl.approve(localUpdated, 'ketua_pelaksana'),
      nextStatus == 'disetujui'
          ? 'Surat disahkan oleh Ketua Pelaksana dan QR Code aktif.'
          : 'Tanda tangan Ketua Pelaksana dan Cap Panitia berhasil.',
    );
  }

  Future<void> _approveAsKetuaHimatif() async {
    final guardErr = _guardStageAction('approve:ketua_himatif');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    final user = context.read<AuthController>().user;
    final docsCtrl = context.read<DocumentsController>();
    final needsPembina = _doc.requiresPembina;
    final localUpdated = _doc.copyWith(
      ketuaApproval: ApprovalStage(
        by: user?.name.isNotEmpty == true
            ? user!.name
            : 'Naufal Miftakhul Siddiq',
        npmOrNip: user?.idNum.isNotEmpty == true ? user!.idNum : '2440506060',
        at: _currentIndonesianDate(),
      ),
      status: needsPembina ? 'menunggu_pembina' : 'disetujui',
    );
    await _handleAction(
      () => docsCtrl.approve(localUpdated, 'ketua_himatif'),
      needsPembina
          ? 'Surat diparaf dan diteruskan ke Dekanat FT UNTIDAR.'
          : 'Surat disahkan resmi oleh Ketua HIMATIF UNTIDAR dan QR Code aktif.',
    );
  }

  void _openDispositionModal() {
    final guardErr = _guardStageAction('approve:wadek');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    showDialog(
      context: context,
      builder: (_) => _DispositionModal(
        onConfirm: (note) async {
          final recheck = _guardStageAction('approve:wadek');
          if (recheck != null) {
            _showGuardError(recheck);
            return;
          }
          final user = context.read<AuthController>().user;
          final docsCtrl = context.read<DocumentsController>();
          final localUpdated = _doc.copyWith(
            pembinaApproval: ApprovalStage(
              by: user?.name.isNotEmpty == true
                  ? user!.name
                  : 'Dr. Sigit Iswahyudi, S.T., M.T.',
              npmOrNip: user?.idNum.isNotEmpty == true
                  ? user!.idNum
                  : '197510302021211005',
              at: _currentIndonesianDate(),
            ),
            dispositionNote: note,
            status: 'disetujui',
          );
          await _handleAction(
            () => docsCtrl.approve(
              localUpdated,
              'wadek',
              dispositionNote: note,
            ),
            'Disposisi Wadek disimpan dan QR Code diterbitkan.',
          );
        },
      ),
    );
  }

  void _openRevisionRequestModal() {
    final guardErr = _guardStageAction('reject');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    showDialog(
      context: context,
      builder: (_) => _RevisionRequestModal(
        onConfirm: (reason) async {
          final recheck = _guardStageAction('reject');
          if (recheck != null) {
            _showGuardError(recheck);
            return;
          }
          final role = context.read<AuthController>().currentRole;
          final docsCtrl = context.read<DocumentsController>();
          final localUpdated = _doc.copyWith(
            status: 'revisi',
            revisionNotes: reason,
          );
          await _handleAction(
            () => docsCtrl.reject(localUpdated, role, reason),
            'Surat dikembalikan ke Sekretaris Panitia untuk revisi.',
            snackColor: AppTheme.sealAmber,
          );
        },
      ),
    );
  }

  Future<void> _openEditRevisionModal() async {
    final normalizedStatus =
        _doc.status == 'perlu_revisi' ? 'revisi' : _doc.status;
    final hasPriorSig = _doc.secretaryApproval != null ||
        _doc.pelaksanaApproval != null ||
        _doc.ketuaApproval != null ||
        _doc.pembinaApproval != null;
    final needsReset = normalizedStatus != 'revisi' &&
        (hasPriorSig || normalizedStatus != 'menunggu_sekretaris');

    final guardErr = _guardStageAction(needsReset ? 'edit:reset' : 'edit');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }

    if (needsReset) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Immutability Pasca-TTD'),
          content: const Text(
            'Surat ini sudah memiliki paraf sehingga data intinya terkunci.\n\nMengedit isi surat akan MERESET seluruh paraf/TTD dan mengulang alur dari awal (Menunggu Paraf Sekretaris). Lanjutkan?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Lanjut & Reset TTD'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    showDialog(
      context: context,
      builder: (_) => _EditRevisionModal(
        doc: _doc,
        onSave: (editedFields) async {
          final recheck = _guardStageAction(needsReset ? 'edit:reset' : 'edit');
          if (recheck != null) {
            _showGuardError(recheck);
            return;
          }
          final formalCheck = ScheduleValidator.validateFormalLetterFields(
            title: (editedFields['title'] ?? '').toString(),
            eventName: (editedFields['eventName'] ?? '').toString(),
            destination: _doc.destination,
            location: (editedFields['location'] ?? '').toString(),
            borrowedItems: _doc.borrowedItems,
          );
          if (!formalCheck.ok) {
            _showGuardError(formalCheck.message);
            return;
          }
          final scheduleCheck = ScheduleValidator.validateEventSchedule(
            (editedFields['eventDate'] ?? '').toString(),
            (editedFields['eventTime'] ?? '').toString(),
            letterDate: _doc.createdAt,
          );
          if (!scheduleCheck.ok) {
            _showGuardError(scheduleCheck.message);
            return;
          }
          final user = context.read<AuthController>().user;
          final docsCtrl = context.read<DocumentsController>();
          final apiPayload = <String, dynamic>{
            ...editedFields,
            'letterDate': _doc.createdAt,
            if (needsReset) 'resetWorkflow': true,
          };
          final localUpdated = _doc.copyWith(
            title: editedFields['title'],
            eventName: editedFields['eventName'],
            location: editedFields['location'],
            eventDate: editedFields['eventDate'],
            eventTime: editedFields['eventTime'],
            contactPerson: editedFields['contactPerson'],
            status: needsReset ? 'menunggu_sekretaris' : 'menunggu_pelaksana',
            revisionNotes: '',
            secretaryApproval: needsReset
                ? null
                : ApprovalStage(
                    by: user?.name.isNotEmpty == true
                        ? user!.name
                        : _doc.secretaryName,
                    npmOrNip: user?.idNum.isNotEmpty == true
                        ? user!.idNum
                        : _doc.secretaryNim,
                    at: '${_currentIndonesianDate()} (Revisi)',
                  ),
            clearPelaksanaApproval: true,
            clearKetuaApproval: true,
            clearPembinaApproval: true,
            dispositionNote: '',
          );
          await _handleAction(
            () => docsCtrl.edit(localUpdated, apiPayload),
            needsReset
                ? 'Perubahan disimpan & seluruh TTD/paraf sebelumnya di-reset ke tahap awal.'
                : 'Berkas diperbaiki dan diajukan ulang ke Ketua Pelaksana.',
          );
        },
      ),
    );
  }

  void _copyShareSummary() {
    final verifyLink = _doc.qrToken.isNotEmpty
        ? '${ApiConfig.webOrigin}/verify.html?token=${_doc.qrToken}'
        : '${ApiConfig.webOrigin}/review.html?id=${_doc.id}';
    final summary = [
      'ValidIn FT UNTIDAR',
      'Nomor Surat: ${_doc.regNumber}',
      'Perihal: ${_doc.title}',
      'Kegiatan: ${_doc.eventName}',
      'Lokasi: ${_doc.location}',
      'Waktu: ${_doc.eventDate} (${_doc.eventTime})',
      'Status: ${_doc.status}',
      'Tautan Verifikasi: $verifyLink',
    ].join('\n');
    Clipboard.setData(ClipboardData(text: summary));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content:
            Text('Ringkasan surat dan tautan verifikasi disalin ke clipboard.'),
        backgroundColor: AppTheme.navy900,
      ),
    );
  }

  void _confirmDelete() {
    final guardErr = _guardStageAction('delete');
    if (guardErr != null) {
      _showGuardError(guardErr);
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Berkas Surat?'),
        content: Text(
            'Nomor Surat: ${_doc.regNumber}\nPerihal: ${_doc.title}\n\nApakah Anda yakin ingin menghapus berkas surat ini dari arsip ValidIn? Data yang dihapus tidak dapat dipulihkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final docsCtrl = context.read<DocumentsController>();
              final res = await docsCtrl.delete(_doc.id);
              if (!ctx.mounted || !mounted) return;
              Navigator.pop(ctx);
              if (!res.isOk) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text(res.errorMessage ?? 'Gagal menghapus berkas.'),
                    backgroundColor: AppTheme.sealRed,
                  ),
                );
                return;
              }
              Navigator.pop(context, true);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(
                        'Berkas surat ${_doc.regNumber} berhasil dihapus.')),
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthController>().currentRole;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F1EF),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Lembar Surat Resmi',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            Text(
              _doc.regNumber,
              style: const TextStyle(
                  fontSize: 9,
                  fontFamily: 'monospace',
                  color: Color(0xFF94A3B8)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Salin Ringkasan & Link Verifikasi',
            onPressed: _copyShareSummary,
          ),
          if (!ScheduleValidator.isDocumentExpired(_doc.status, _doc.eventDate) &&
              ['menunggu_sekretaris', 'menunggu_pelaksana', 'revisi', 'perlu_revisi']
                  .contains(_doc.status) &&
              role == 'sekretaris')
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFFCA5A5)),
              tooltip: 'Hapus Berkas Surat',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  // ── Revision Banner (if returned for revision) ──
                  if (_doc.isRevision) ...[
                    _RevisionCalloutCard(
                      notes: _doc.revisionNotes,
                      canEdit: role == 'sekretaris',
                      onEdit: _openEditRevisionModal,
                    ),
                    const SizedBox(height: 14),
                  ],

                  // ── Surat Fisik (Official Paper) ──
                  _OfficialPaperCard(doc: _doc),
                  const SizedBox(height: 14),

                  // ── Attachment Info ──
                  if (_doc.attachmentName.isNotEmpty) ...[
                    _AttachmentInfoCard(doc: _doc),
                    const SizedBox(height: 14),
                  ],

                  // ── Audit Trail ──
                  _AuditTrailCard(doc: _doc),
                  const SizedBox(height: 14),

                  // ── Action Panel ──
                  _ActionPanel(
                    doc: _doc,
                    role: role,
                    onSignSekretaris: _signAsSekretaris,
                    onSignPelaksana: _signAsPelaksana,
                    onApproveKetua: _approveAsKetuaHimatif,
                    onOpenDisposition: _openDispositionModal,
                    onRequestRevision: _openRevisionRequestModal,
                    onEditRevision: _openEditRevisionModal,
                    onDelete: _confirmDelete,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Official Paper Card ───────────────────────────────────────────────────────

class _OfficialPaperCard extends StatelessWidget {
  final LetterDocument doc;
  const _OfficialPaperCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        children: [
          // Disposition handwritten box (yellow, top-right style)
          if (doc.isApproved && doc.dispositionNote.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFFFEFCE8),
                border: Border(
                    bottom: BorderSide(color: Color(0xFFCA8A04), width: 1.5)),
                borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('📌 Disposisi Pejabat Fakultas Teknik',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF854D0E),
                          letterSpacing: 0.5)),
                  const SizedBox(height: 3),
                  Text(doc.dispositionNote,
                      style: const TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: Color(0xFF713F12),
                          height: 1.4)),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Kop Surat ──
                _KopSurat(),
                const Divider(thickness: 2, height: 24),

                // ── Metadata ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Table(
                        columnWidths: const {
                          0: IntrinsicColumnWidth(),
                          1: FlexColumnWidth(),
                        },
                        children: [
                          _metaRow('Nomor', doc.regNumber),
                          _metaRow('Lampiran', '-'),
                          _metaRow(
                            'Perihal',
                            doc.title.isNotEmpty
                                ? doc.title
                                : doc.type.split('/').first.trim(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Text(
                        'Magelang, ${doc.createdAt.isNotEmpty ? doc.createdAt : (doc.secretaryApproval?.at ?? '-')}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 10, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ── Destinasi ──
                Text(
                  doc.destination.replaceAll(' di ', '\ndi '),
                  style: const TextStyle(fontSize: 11, height: 1.4),
                ),
                const SizedBox(height: 14),

                // ── Body ──
                const Text('Dengan hormat,', style: TextStyle(fontSize: 11)),
                const SizedBox(height: 6),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                        fontSize: 11, color: AppTheme.textPrimary, height: 1.6),
                    children: [
                      const TextSpan(
                          text:
                              '        Berdasarkan Program Kerja Himpunan Mahasiswa Teknologi Informasi Universitas Tidar (HIMATIF UNTIDAR) 2026 yang akan mengadakan kegiatan '),
                      TextSpan(
                        text: doc.eventName,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const TextSpan(text: ' pada:'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ── Tabel Detail ──
                _DetailTable(doc: doc),
                const SizedBox(height: 12),

                if (doc.participantName.isNotEmpty) ...[
                  const Text(
                    'Maka kami selaku panitia bermaksud memohon izin untuk mahasiswa berikut:',
                    style: TextStyle(
                        fontSize: 11, color: AppTheme.textPrimary, height: 1.6),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.borderLight),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Table(
                      columnWidths: const {
                        0: IntrinsicColumnWidth(),
                        1: FlexColumnWidth(),
                      },
                      children: [
                        _metaRow('Nama', doc.participantName),
                        _metaRow(
                            'NPM',
                            doc.participantNim.isNotEmpty
                                ? doc.participantNim
                                : '-'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Untuk dapat mengikuti dan menyelesaikan seluruh kegiatan ${doc.eventName} dan tidak mengikuti kegiatan lain di luar ${doc.eventName}.\n\nDemikian surat permohonan ini kami sampaikan. Atas perhatian Saudara/i kami ucapkan terima kasih.',
                    style: const TextStyle(
                        fontSize: 11, color: AppTheme.textPrimary, height: 1.6),
                  ),
                ] else
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textPrimary,
                          height: 1.6),
                      children: [
                        const TextSpan(
                            text:
                                'Sehubungan dengan kegiatan tersebut, kami selaku panitia bermaksud mengajukan '),
                        TextSpan(
                          text: doc.borrowedItems.isNotEmpty
                              ? doc.borrowedItems
                              : doc.location,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(
                            text:
                                ' demi terlaksananya kegiatan tersebut.\n\nDemikian surat permohonan ini kami sampaikan. Atas perhatian Bapak/Ibu kami ucapkan terima kasih.'),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),

                // ── Tanda Tangan Matrix ──
                _SignatureMatrix(doc: doc),
                const SizedBox(height: 12),

                // ── QR Seal (if approved and all required authority seals verified) ──
                if (doc.isApproved &&
                    IdentityValidator.resolveVerifiedApprovalStamp(
                            doc: doc, role: 'ketua_pelaksana')
                        .verified &&
                    (!doc.requiresKetua ||
                        IdentityValidator.resolveVerifiedApprovalStamp(
                                doc: doc, role: 'ketua_himatif')
                            .verified) &&
                    (!doc.requiresPembina ||
                        IdentityValidator.resolveVerifiedApprovalStamp(
                                doc: doc, role: 'wadek')
                            .verified))
                  _QrSeal(doc: doc),

                // ── Contact Person ──
                const Divider(height: 20),
                Row(
                  children: [
                    const Text('Contact Person: ',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.w700)),
                    Expanded(
                      child: Text(
                        doc.contactName.isNotEmpty
                            ? '${doc.contactPerson} (${doc.contactName})'
                            : doc.contactPerson,
                        style: const TextStyle(
                            fontSize: 10, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TableRow _metaRow(String key, String value) {
    return TableRow(children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 3, right: 6),
        child: Text(key,
            style:
                const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text(': $value',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

// ── Kop Surat ────────────────────────────────────────────────────────────────

class _KopSurat extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          'assets/img/logo_untidar.png',
          width: 48,
          height: 48,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.school, size: 44, color: AppTheme.untidarBlue),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            children: [
              Text('HIMPUNAN MAHASISWA TEKNOLOGI INFORMASI',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navy900,
                      letterSpacing: 0.3)),
              Text('UNIVERSITAS TIDAR',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.untidarBlue)),
              SizedBox(height: 3),
              Text(
                'Alamat: Jalan Kapten Suparman 39 Magelang 56116\nTelp. (0293) 364113  |  ft.untidar.ac.id  |  untidarhimatif@gmail.com',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 8, color: AppTheme.textSecondary, height: 1.4),
              ),
            ],
          ),
        ),
        Image.asset(
          'assets/img/logo_himatif.jpg',
          width: 44,
          height: 44,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.groups, size: 44, color: AppTheme.untidarBlue),
        ),
      ],
    );
  }
}

// ── Detail Table ─────────────────────────────────────────────────────────────

class _DetailTable extends StatelessWidget {
  final LetterDocument doc;
  const _DetailTable({required this.doc});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.borderLight),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Table(
        columnWidths: const {
          0: IntrinsicColumnWidth(),
          1: FlexColumnWidth(),
        },
        children: [
          _row('Hari, Tanggal', doc.eventDate),
          _row('Waktu', doc.eventTime),
          _row('Tempat', doc.location),
        ],
      ),
    );
  }

  TableRow _row(String key, String val) {
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(key,
              style:
                  const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(': $val',
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

// ── Signature Matrix ──────────────────────────────────────────────────────────

class _SignatureMatrix extends StatelessWidget {
  final LetterDocument doc;
  const _SignatureMatrix({required this.doc});

  @override
  Widget build(BuildContext context) {
    final pelSeal = IdentityValidator.resolveVerifiedApprovalStamp(
      doc: doc,
      role: 'ketua_pelaksana',
    );
    final secSeal = IdentityValidator.resolveVerifiedApprovalStamp(
      doc: doc,
      role: 'sekretaris',
    );
    final ketSeal = IdentityValidator.resolveVerifiedApprovalStamp(
      doc: doc,
      role: 'ketua_himatif',
    );
    final wadSeal = IdentityValidator.resolveVerifiedApprovalStamp(
      doc: doc,
      role: 'wadek',
    );

    final pelDisplayName = pelSeal.verified ? pelSeal.name : doc.submitterName;
    final pelDisplayId = pelSeal.verified
        ? pelSeal.idNum
        : (doc.submitterNim.isNotEmpty ? doc.submitterNim : '-');
    final secDisplayName = secSeal.verified
        ? secSeal.name
        : (doc.secretaryName.isNotEmpty
            ? doc.secretaryName
            : 'Sekretaris Panitia');
    final secDisplayId = secSeal.verified
        ? secSeal.idNum
        : (doc.secretaryNim.isNotEmpty ? doc.secretaryNim : '-');
    final ketDisplayName = ketSeal.verified
        ? ketSeal.name
        : (doc.ketuaName.isNotEmpty ? doc.ketuaName : 'Naufal Miftakhul Siddiq');
    final ketDisplayId = ketSeal.verified
        ? ketSeal.idNum
        : (doc.ketuaNim.isNotEmpty ? doc.ketuaNim : '2440506060');
    final wadDisplayName = wadSeal.verified
        ? wadSeal.name
        : (doc.pembinaName.isNotEmpty
            ? doc.pembinaName
            : 'Dr. Sigit Iswahyudi, S.T., M.T.');
    final wadDisplayId = wadSeal.verified
        ? wadSeal.idNum
        : (doc.pembinaNip.isNotEmpty ? doc.pembinaNip : '197510302021211005');

    return Column(
      children: [
        const Align(
          alignment: Alignment.center,
          child: Text('Hormat kami,',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
                child: _SignBox(
              title: 'Ketua Pelaksana,',
              name: pelDisplayName,
              nim: 'NPM. $pelDisplayId',
              isApproved: pelSeal.verified,
              isRejectedSeal: pelSeal.hasApproval && !pelSeal.verified,
              approvedAt: pelSeal.verified ? pelSeal.at : null,
              signText: pelSeal.verified ? _shortSign(pelSeal.name) : '',
              stampLabel: 'PANITIA\nPELAKSANA',
              stampColor: const Color(0xFF2563EB),
            )),
            const SizedBox(width: 12),
            Expanded(
                child: _SignBox(
              title: 'Sekretaris,',
              name: secDisplayName,
              nim: 'NPM. $secDisplayId',
              isApproved: secSeal.verified,
              isRejectedSeal: secSeal.hasApproval && !secSeal.verified,
              approvedAt: secSeal.verified ? secSeal.at : null,
              signText: secSeal.verified ? _shortSign(secSeal.name) : '',
              stampLabel: null,
              stampColor: null,
            )),
          ],
        ),
        if (doc.requiresKetua || doc.requiresPembina) ...[
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.center,
            child: Text('Mengetahui,',
                style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (doc.requiresKetua)
                Expanded(
                  child: Align(
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth:
                              doc.requiresPembina ? double.infinity : 220),
                      child: _SignBox(
                        title: 'Ketua HIMATIF UNTIDAR,',
                        name: ketDisplayName,
                        nim: 'NPM. $ketDisplayId',
                        isApproved: ketSeal.verified,
                        isRejectedSeal:
                            ketSeal.hasApproval && !ketSeal.verified,
                        approvedAt: ketSeal.verified ? ketSeal.at : null,
                        signText:
                            ketSeal.verified ? _shortSign(ketSeal.name) : '',
                        stampLabel: 'HIMATIF\nUNTIDAR',
                        stampColor: AppTheme.untidarBlue,
                      ),
                    ),
                  ),
                ),
              if (doc.requiresKetua && doc.requiresPembina)
                const SizedBox(width: 12),
              if (doc.requiresPembina)
                Expanded(
                  child: Align(
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: doc.requiresKetua ? double.infinity : 240),
                      child: _SignBox(
                        title: 'Wakil Dekan Bid. Akademik & Kemahasiswaan FT,',
                        name: wadDisplayName,
                        nim: 'NIP. $wadDisplayId',
                        isApproved: wadSeal.verified,
                        isRejectedSeal:
                            wadSeal.hasApproval && !wadSeal.verified,
                        approvedAt: wadSeal.verified ? wadSeal.at : null,
                        signText:
                            wadSeal.verified ? _shortSign(wadSeal.name) : '',
                        stampLabel: 'FAKULTAS\nTEKNIK',
                        stampColor: const Color(0xFF15803D),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _shortSign(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length <= 1) return name;
    return '${parts.first} ${parts[1][0]}.';
  }
}

class _SignBox extends StatelessWidget {
  final String title;
  final String name;
  final String nim;
  final bool isApproved;
  final bool isRejectedSeal;
  final String? approvedAt;
  final String signText;
  final String? stampLabel;
  final Color? stampColor;

  const _SignBox({
    required this.title,
    required this.name,
    required this.nim,
    required this.isApproved,
    this.isRejectedSeal = false,
    this.approvedAt,
    required this.signText,
    this.stampLabel,
    this.stampColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.borderLight),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: isApproved
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      if (stampLabel != null && stampColor != null)
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: stampColor!,
                                width: 1.5,
                                style: BorderStyle.solid),
                          ),
                          alignment: Alignment.center,
                          child: Text(stampLabel!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 6,
                                  fontWeight: FontWeight.w800,
                                  color: stampColor,
                                  letterSpacing: 0.3)),
                        ),
                      Text(signText,
                          style: const TextStyle(
                              fontSize: 16,
                              fontStyle: FontStyle.italic,
                              color: AppTheme.untidarBlue,
                              fontFamily: 'serif')),
                    ],
                  )
                : isRejectedSeal
                    ? const Center(
                        child: Text('Stempel ditahan\nIdentitas tidak valid',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.sealRed)),
                      )
                    : const Center(
                        child: Text('Menunggu\ntanda tangan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 9,
                                fontStyle: FontStyle.italic,
                                color: AppTheme.textTertiary))),
          ),
          if (isApproved && approvedAt != null)
            Text('(${approvedAt!})',
                style: const TextStyle(
                    fontSize: 8,
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.w700)),
          const Divider(height: 10),
          Text(name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800)),
          Text(nim,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 8, color: AppTheme.textTertiary)),
        ],
      ),
    );
  }
}

// ── QR Seal Box ───────────────────────────────────────────────────────────────

class _QrSeal extends StatelessWidget {
  final LetterDocument doc;
  const _QrSeal({required this.doc});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.sealGreen, width: 1.5),
        borderRadius: BorderRadius.circular(6),
        color: AppTheme.sealGreenBg,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppTheme.borderLight),
              borderRadius: BorderRadius.circular(4),
            ),
            child: QrImageView(
              data: '${ApiConfig.webOrigin}/verify.html?token=${doc.qrToken}',
              version: QrVersions.auto,
              size: 60,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TERVERIFIKASI RESMI SISTEM VALIDIN UNTIDAR',
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.sealGreen,
                        letterSpacing: 0.3)),
                const SizedBox(height: 2),
                Text('UUID: ${doc.qrToken}',
                    style: const TextStyle(
                        fontSize: 8,
                        fontFamily: 'monospace',
                        color: AppTheme.textTertiary)),
                const SizedBox(height: 2),
                const Text(
                    'Satpam kampus dapat memindai QR ini untuk memastikan izin pembukaan gedung/ruang kelas.',
                    style: TextStyle(
                        fontSize: 8,
                        color: AppTheme.textSecondary,
                        height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Audit Trail Card ──────────────────────────────────────────────────────────

class _AuditTrailCard extends StatelessWidget {
  final LetterDocument doc;
  const _AuditTrailCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    final hasSecretary = doc.secretaryApproval != null;
    final hasPelaksana = doc.pelaksanaApproval != null;
    final hasKetua = doc.ketuaApproval != null;
    final isApproved = doc.isApproved;
    final isStopped = doc.isRevision || doc.status == 'dicabut';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('Alur Pengesahan Berjenjang',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navy900)),
                ),
                const SizedBox(width: 8),
                _StatusBadge(doc.status),
              ],
            ),
            const SizedBox(height: 12),
            _auditStep(
                '1',
                'Paraf Sekretaris Panitia',
                doc.secretaryApproval?.by ?? doc.secretaryName,
                hasSecretary
                    ? 'Diparaf (${doc.secretaryApproval!.at})'
                    : 'Menunggu Paraf',
                hasSecretary,
                !isStopped && !hasSecretary),
            _auditStep(
                '2',
                'Tanda Tangan Ketua Pelaksana',
                doc.pelaksanaApproval?.by ?? doc.submitterName,
                hasPelaksana
                    ? 'Ditandatangani (${doc.pelaksanaApproval!.at})'
                    : 'Menunggu',
                hasPelaksana,
                !isStopped && hasSecretary && !hasPelaksana),
            if (doc.requiresKetua)
              _auditStep(
                  '3',
                  'Paraf & Cap Ketua HIMATIF',
                  doc.ketuaApproval?.by ?? 'Naufal Miftakhul Siddiq',
                  hasKetua
                      ? 'Diparaf (${doc.ketuaApproval!.at})'
                      : 'Menunggu Peninjauan Ormawa',
                  hasKetua,
                  !isStopped && hasPelaksana && !hasKetua),
            if (doc.requiresPembina)
              _auditStep(
                  doc.requiresKetua ? '4' : '3',
                  'Disposisi & Pengesahan Wadek FT',
                  doc.pembinaApproval?.by ?? 'Dr. Sigit Iswahyudi, S.T., M.T.',
                  isApproved
                      ? 'Disahkan (${doc.pembinaApproval?.at ?? '-'})'
                      : 'Menunggu Disposisi Fakultas',
                  isApproved,
                  !isStopped &&
                      (doc.requiresKetua ? hasKetua : hasPelaksana) &&
                      !isApproved),
            _auditStep(
                '★',
                'Penerbitan QR Code Verifikasi',
                '',
                isApproved
                    ? 'Surat Sah & QR Siap Dipindai'
                    : (doc.requiresPembina
                        ? 'Otomatis aktif setelah disetujui Wadek'
                        : (doc.requiresKetua
                            ? 'Otomatis aktif setelah disetujui Ketua HIMATIF'
                            : 'Otomatis aktif setelah ditandatangani Ketua Pelaksana')),
                isApproved,
                false),
          ],
        ),
      ),
    );
  }

  Widget _auditStep(String num, String label, String by, String meta,
      bool isDone, bool isActive) {
    Color bgColor, borderColor, textColor;
    if (isDone) {
      bgColor = const Color(0xFFECFDF5);
      borderColor = AppTheme.sealGreen;
      textColor = AppTheme.sealGreen;
    } else if (isActive) {
      bgColor = const Color(0xFFEFF6FF);
      borderColor = const Color(0xFF2563EB);
      textColor = const Color(0xFF2563EB);
    } else {
      bgColor = const Color(0xFFF4F4F5);
      borderColor = AppTheme.borderStrong;
      textColor = AppTheme.textTertiary;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(num,
                style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    color: textColor)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700)),
                Text(by.isNotEmpty ? '$by • $meta' : meta,
                    style: const TextStyle(
                        fontSize: 10, color: AppTheme.textTertiary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Action Panel ──────────────────────────────────────────────────────────────

class _ActionPanel extends StatelessWidget {
  final LetterDocument doc;
  final String role;
  final VoidCallback onSignSekretaris;
  final VoidCallback onSignPelaksana;
  final VoidCallback onApproveKetua;
  final VoidCallback onOpenDisposition;
  final VoidCallback onRequestRevision;
  final VoidCallback onEditRevision;
  final VoidCallback onDelete;

  const _ActionPanel({
    required this.doc,
    required this.role,
    required this.onSignSekretaris,
    required this.onSignPelaksana,
    required this.onApproveKetua,
    required this.onOpenDisposition,
    required this.onRequestRevision,
    required this.onEditRevision,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final activeUser = context.watch<AuthController>().user;
    final activeNim =
        IdentityValidator.normalizeIdNumber(activeUser?.idNum ?? '');
    final activeName = IdentityValidator.normalizeName(activeUser?.name ?? '');
    final docSecNim = IdentityValidator.normalizeIdNumber(doc.secretaryNim);
    final docSecName = IdentityValidator.normalizeName(doc.secretaryName);
    final registeredSecs = IdentityValidator.officialsForRole('sekretaris');
    final matchedRegSec = registeredSecs.cast<AuthorityOfficial?>().firstWhere(
          (o) =>
              o != null &&
              ((docSecNim.isNotEmpty &&
                      IdentityValidator.normalizeIdNumber(o.idNum) ==
                          docSecNim) ||
                  (docSecName.isNotEmpty &&
                      IdentityValidator.normalizeName(o.name) == docSecName)),
          orElse: () => null,
        );
    final ownsAsSecretary = role == 'sekretaris' &&
        (matchedRegSec == null ||
            (IdentityValidator.normalizeIdNumber(matchedRegSec.idNum) ==
                    activeNim &&
                IdentityValidator.normalizeName(matchedRegSec.name) ==
                    activeName));
    final showSecretaryManageSection = role == 'sekretaris';
    final foreignOwnerName = doc.secretaryName.trim().isNotEmpty
        ? doc.secretaryName.trim()
        : 'Sekretaris lain';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tindakan Akun Terhubung',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy900)),
            const SizedBox(height: 12),
            _buildActions(context),
            if (showSecretaryManageSection) ...[
              const Divider(height: 24),
              if (ownsAsSecretary) ...[
                if (!doc.isRevision) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: onEditRevision,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(
                        doc.status == 'menunggu_sekretaris'
                            ? 'Edit Data Surat'
                            : 'Edit Data & Reset TTD',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline,
                        size: 16, color: Color(0xFFDC2626)),
                    label: const Text('Hapus Berkas Surat Ini',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFDC2626))),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                  ),
                ),
              ] else
                Tooltip(
                  message:
                      'Akses ditolak: Surat ini dikelola oleh $foreignOwnerName.',
                  child: SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.lock_outline, size: 16),
                      label: Text(
                        'Dikelola oleh $foreignOwnerName',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final activeUser = context.watch<AuthController>().user;
    final isExpired =
        ScheduleValidator.isDocumentExpired(doc.status, doc.eventDate);

    if (doc.status == 'dicabut') {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: const Text(
          'Izin & QR Code Dicabut — Dokumen ini terkunci permanen sebagai arsip audit (tidak dapat diedit/disahkan ulang) dan slot ruangan telah dilepas. Untuk penjadwalan ulang, silakan ajukan surat pengganti baru melalui tab Ajukan.',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.sealRed,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (isExpired) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.sealAmberBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.sealAmberBorder),
        ),
        child: const Text(
          'Status Kedaluwarsa — Tanggal kegiatan telah lewat sehingga berkas dan QR terkunci permanen.',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.sealAmber,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (doc.isRevision) {
      if (role == 'sekretaris') {
        final revCheck = activeUser == null
            ? const SignerIdentityCheckResult(ok: false)
            : IdentityValidator.checkExactSignerIdentity(
                doc: doc,
                user: activeUser,
                roleOverride: 'sekretaris',
              );
        if (!revCheck.ok) {
          return _disabledSignWithNotice(
            '✏️ Perbaiki & Ajukan Ulang Surat',
            revCheck,
          );
        }
        return Column(
          children: [
            _actionBtn('✏️ Perbaiki & Ajukan Ulang Surat',
                const Color(0xFFD97706), onEditRevision),
            const SizedBox(height: 6),
            const Text(
                'Setelah diperbaiki, surat akan diajukan ulang ke Ketua Pelaksana.',
                style: TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
          ],
        );
      }
      return _pendingInfo(
          'Surat sedang dikembalikan ke Sekretaris Panitia untuk perbaikan data.');
    }

    if (role == 'sekretaris') {
      if (doc.secretaryApproval == null) {
        final secCheck = activeUser == null
            ? const SignerIdentityCheckResult(ok: false)
            : IdentityValidator.checkExactSignerIdentity(
                doc: doc,
                user: activeUser,
                roleOverride: 'sekretaris',
              );
        if (!secCheck.ok) {
          return _disabledSignWithNotice('Bubuhi Paraf Sekretaris', secCheck);
        }
        return Column(
          children: [
            _actionBtn('Bubuhi Paraf Sekretaris', const Color(0xFF0284C7),
                onSignSekretaris),
            const SizedBox(height: 6),
            const Text(
                'Paraf Anda memvalidasi format surat sebelum disahkan Ketua Pelaksana.',
                style: TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
          ],
        );
      }
      return _doneInfo(
          '✓ Paraf Sekretaris telah dibubuhkan (${doc.secretaryApproval!.by}).');
    }

    if (role == 'ketua_pelaksana') {
      if (doc.pelaksanaApproval == null) {
        if (doc.secretaryApproval == null) {
          final secLabel = doc.secretaryName.isNotEmpty
              ? doc.secretaryName
              : 'Sekretaris Panitia';
          return _pendingInfo(
              'Menunggu paraf awal $secLabel sebelum dapat ditandatangani Ketua Pelaksana.');
        }
        final pelCheck = activeUser == null
            ? const SignerIdentityCheckResult(ok: false)
            : IdentityValidator.checkExactSignerIdentity(
                doc: doc,
                user: activeUser,
                roleOverride: 'ketua_pelaksana',
              );
        final finalByPelaksana = !doc.requiresKetua && !doc.requiresPembina;
        final pelBtnLabel = finalByPelaksana
            ? 'Tandatangani & Sahkan Surat'
            : 'Tandatangani & Bubuhi Cap Panitia';
        if (!pelCheck.ok) {
          return _disabledSignWithNotice(pelBtnLabel, pelCheck);
        }
        final pelNextHint = doc.requiresKetua
            ? 'Anda memberikan persetujuan operasional sebelum diajukan ke Ketua HIMATIF.'
            : (doc.requiresPembina
                ? 'Setelah ditandatangani Ketua Pelaksana, surat langsung diteruskan ke Wadek FT.'
                : 'Surat ini hanya ditandatangani Sekretaris & Ketua Pelaksana; tanda tangan Anda langsung mengesahkan surat & QR.');
        return Column(
          children: [
            _actionBtn(pelBtnLabel, const Color(0xFF2563EB), onSignPelaksana),
            const SizedBox(height: 8),
            _revisionBtn(onRequestRevision),
            const SizedBox(height: 6),
            Text(pelNextHint,
                style: const TextStyle(
                    fontSize: 10, color: AppTheme.textSecondary)),
          ],
        );
      }
      if (doc.isApproved) {
        return _doneInfo(
            '✓ Surat telah ditandatangani Ketua Pelaksana dan berstatus Disahkan.');
      }
      if (!doc.requiresKetua) {
        return _doneInfo(
            '✓ Surat telah ditandatangani Ketua Pelaksana. Menunggu disposisi Wakil Dekan FT.');
      }
      return _doneInfo(
          '✓ Surat telah ditandatangani Ketua Pelaksana. Menunggu paraf Ketua HIMATIF.');
    }

    if (role == 'ketua_himatif') {
      if (!doc.requiresKetua) {
        return _pendingInfo(
            'Surat ini tidak mencantumkan penandatangan Ketua HIMATIF.');
      }
      if (doc.ketuaApproval == null && doc.pelaksanaApproval != null) {
        final ketCheck = activeUser == null
            ? const SignerIdentityCheckResult(ok: false)
            : IdentityValidator.checkExactSignerIdentity(
                doc: doc,
                user: activeUser,
                roleOverride: 'ketua_himatif',
              );
        if (!ketCheck.ok) {
          return _disabledSignWithNotice(
              'Beri Paraf & Cap HIMATIF UNTIDAR', ketCheck);
        }
        return Column(
          children: [
            _actionBtn('Beri Paraf & Cap HIMATIF UNTIDAR',
                const Color(0xFF1D4ED8), onApproveKetua),
            const SizedBox(height: 8),
            _revisionBtn(onRequestRevision),
          ],
        );
      }
      if (doc.ketuaApproval != null) {
        return _doneInfo(
            '✓ Paraf dan cap resmi Ketua HIMATIF telah dibubuhkan.');
      }
      return _pendingInfo(
          'Surat masih dalam tahap paraf panitia sebelum masuk ke Ketua HIMATIF.');
    }

    if (role == 'wadek') {
      if (!doc.requiresPembina) {
        return _pendingInfo(
            'Surat ini tidak memerlukan pengesahan Wakil Dekan FT.');
      }
      final readyForWadek = doc.requiresKetua
          ? doc.ketuaApproval != null
          : doc.pelaksanaApproval != null;
      if (readyForWadek && !doc.isApproved) {
        final wadCheck = activeUser == null
            ? const SignerIdentityCheckResult(ok: false)
            : IdentityValidator.checkExactSignerIdentity(
                doc: doc,
                user: activeUser,
                roleOverride: 'wadek',
              );
        if (!wadCheck.ok) {
          return _disabledSignWithNotice(
              'Tulis Disposisi & Sahkan QR Code', wadCheck);
        }
        return Column(
          children: [
            _actionBtn('Tulis Disposisi & Sahkan QR Code', AppTheme.sealGreen,
                onOpenDisposition),
            const SizedBox(height: 8),
            _revisionBtn(onRequestRevision),
            const SizedBox(height: 6),
            const Text(
                'Pengesahan Anda akan mengaktifkan QR Code resmi untuk Petugas Satpam.',
                style: TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
          ],
        );
      }
      if (doc.isApproved) {
        return _doneInfo(
            '✓ Surat telah disahkan resmi oleh Wakil Dekan I FT UNTIDAR.');
      }
      return _pendingInfo(
          'Surat masih dalam tahap paraf panitia/ormawa sebelum masuk ke meja disposisi Wadek FT.');
    }

    return _pendingInfo('Tidak ada tindakan tersedia untuk akun ini.');
  }

  Widget _revisionBtn(VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.edit_note, size: 17, color: AppTheme.sealAmber),
        label: const Text('Kembalikan untuk Revisi',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.sealAmber)),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppTheme.sealAmberBorder),
          backgroundColor: AppTheme.sealAmberBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
    );
  }

  Widget _disabledSignWithNotice(
    String label,
    SignerIdentityCheckResult check,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _actionBtn(label, AppTheme.navy900, null),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Text(
            'Identitas tidak cocok: Tercantum di surat: ${check.docName} (${check.docId}), sedangkan akun aktif Anda: ${check.userName} (${check.userId}).',
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.sealRed,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback? onTap) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFE4E4E7),
          disabledForegroundColor: AppTheme.textTertiary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _doneInfo(String msg) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.sealGreenBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.sealGreenBorder),
      ),
      child: Text(msg,
          style: const TextStyle(
              fontSize: 11,
              color: AppTheme.sealGreen,
              fontWeight: FontWeight.w600)),
    );
  }

  Widget _pendingInfo(String msg) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Text(msg,
          style: const TextStyle(fontSize: 11, color: AppTheme.textTertiary)),
    );
  }
}

// ── Status Badge ─────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge(this.status);

  @override
  Widget build(BuildContext context) {
    if (status == 'disetujui') {
      return _badge('✓ Disahkan', AppTheme.sealGreen, AppTheme.sealGreenBg,
          AppTheme.sealGreenBorder);
    } else if (status == 'dicabut') {
      return _badge('✕ Dicabut', AppTheme.sealRed, const Color(0xFFFEF2F2),
          const Color(0xFFFECACA));
    } else if (status == 'revisi' || status == 'perlu_revisi') {
      return _badge('⚠ Revisi', AppTheme.sealAmber, AppTheme.sealAmberBg,
          AppTheme.sealAmberBorder);
    }
    return _badge('● Proses', const Color(0xFF2563EB), const Color(0xFFEFF6FF),
        const Color(0xFFBFDBFE));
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

// ── Disposition Modal ─────────────────────────────────────────────────────────

class _DispositionModal extends StatefulWidget {
  final void Function(String) onConfirm;
  const _DispositionModal({required this.onConfirm});

  @override
  State<_DispositionModal> createState() => _DispositionModalState();
}

class _DispositionModalState extends State<_DispositionModal> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _applyPreset(String text) => setState(() => _ctrl.text = text);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pengesahan & Catatan Disposisi Wadek FT',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                  'Catatan ini akan tertulis di lembar fisik surat dan dibaca oleh Petugas Satpam.',
                  style:
                      TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
              const SizedBox(height: 12),
              const Text('PILIH TEMPLATE CEPAT:',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textTertiary,
                      letterSpacing: 0.5)),
              const SizedBox(height: 6),
              _presetBtn('Template A (Gedung & Kelas):',
                  'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.'),
              _presetBtn('Template B (Sound & Alat):',
                  'ACC: Peminjaman fasilitas sound system dan mikrofon diizinkan untuk kegiatan HIMATIF. Harap dijaga dengan baik.'),
              _presetBtn('Template C (Izin Kegiatan):',
                  'ACC: Disetujui pelaksanaan kegiatan sesuai jadwal. Panitia wajib melapor ke pos satpam sebelum dan sesudah acara.'),
              const SizedBox(height: 10),
              TextField(
                controller: _ctrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Teks Catatan Disposisi',
                  labelStyle: TextStyle(fontSize: 12),
                  floatingLabelStyle: TextStyle(fontSize: 12),
                  alignLabelWithHint: true,
                  isDense: true,
                  hintText: 'Tuliskan catatan instruksi satpam...',
                  hintStyle: TextStyle(fontSize: 12),
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        widget.onConfirm(_ctrl.text);
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.sealGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'Sahkan & Terbitkan QR Code',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetBtn(String title, String text) {
    return GestureDetector(
      onTap: () => _applyPreset(text),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 10, color: AppTheme.textPrimary),
            children: [
              TextSpan(
                  text: '$title ',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              TextSpan(text: text),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Revision Banner, Attachment Card, & Revision Modals ─────────────────────

class _RevisionCalloutCard extends StatelessWidget {
  final String notes;
  final bool canEdit;
  final VoidCallback onEdit;

  const _RevisionCalloutCard({
    required this.notes,
    required this.canEdit,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.sealAmberBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.sealAmberBorder, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  size: 18, color: AppTheme.sealAmber),
              SizedBox(width: 6),
              Text('BERKAS DIKEMBALIKAN UNTUK REVISI',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.sealAmber)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            notes.isNotEmpty
                ? notes
                : 'Harap periksa kembali rincian surat permohonan dan ajukan ulang.',
            style: const TextStyle(
                fontSize: 12, color: Color(0xFF78350F), height: 1.4),
          ),
          if (canEdit) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit, size: 15),
                label: const Text('Perbaiki Surat Sekarang',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sealAmber,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AttachmentInfoCard extends StatelessWidget {
  final LetterDocument doc;
  const _AttachmentInfoCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    final sizeLabel = doc.attachmentSizeBytes != null
        ? (doc.attachmentSizeBytes! >= 1024 * 1024
            ? '${(doc.attachmentSizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB'
            : '${(doc.attachmentSizeBytes! / 1024).round()} KB')
        : '1.4 MB';

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: const Icon(Icons.picture_as_pdf,
                  size: 18, color: Color(0xFFDC2626)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('LAMPIRAN BERKAS PDF RESMI',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textTertiary)),
                  const SizedBox(height: 2),
                  Text(
                    '${doc.attachmentName} ($sizeLabel)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: AppTheme.navy900),
                  ),
                ],
              ),
            ),
            const Icon(Icons.verified, size: 16, color: AppTheme.sealGreen),
          ],
        ),
      ),
    );
  }
}

class _RevisionRequestModal extends StatefulWidget {
  final void Function(String) onConfirm;
  const _RevisionRequestModal({required this.onConfirm});

  @override
  State<_RevisionRequestModal> createState() => _RevisionRequestModalState();
}

class _RevisionRequestModalState extends State<_RevisionRequestModal> {
  final _ctrl = TextEditingController(
    text:
        'Mohon lengkapi surat pengantar proposal dan rincian penanggung jawab ruangan.',
  );
  String? _errorText;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kembalikan Surat untuk Revisi',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Tuliskan catatan perbaikan agar Sekretaris Panitia dapat memperbarui data surat tanpa mengulang dari awal.',
                style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctrl,
                maxLines: 3,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                decoration: InputDecoration(
                  labelText: 'Catatan Perbaikan',
                  labelStyle: const TextStyle(fontSize: 12),
                  floatingLabelStyle: const TextStyle(fontSize: 12),
                  alignLabelWithHint: true,
                  isDense: true,
                  errorText: _errorText,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                ),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final reason = _ctrl.text.trim();
                        if (reason.isEmpty) {
                          setState(() =>
                              _errorText = 'Catatan perbaikan wajib diisi.');
                          return;
                        }
                        widget.onConfirm(reason);
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.sealAmber,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'Kirim Permintaan Revisi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditRevisionModal extends StatefulWidget {
  final LetterDocument doc;
  final void Function(Map<String, String>) onSave;
  const _EditRevisionModal({required this.doc, required this.onSave});

  @override
  State<_EditRevisionModal> createState() => _EditRevisionModalState();
}

class _EditRevisionModalState extends State<_EditRevisionModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _eventCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _contactCtrl;

  DateTime? _selectedDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 15, minute: 0);
  bool _untilDone = false;
  String? _modalError;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.doc.title);
    _eventCtrl = TextEditingController(text: widget.doc.eventName);
    _locCtrl = TextEditingController(text: widget.doc.location);
    _dateCtrl = TextEditingController(text: widget.doc.eventDate);
    _timeCtrl = TextEditingController(text: widget.doc.eventTime);
    _selectedDate = ScheduleValidator.parseFirstDate(widget.doc.eventDate);
    final untilDoneMatch = RegExp(
      r'(\d{1,2})[:.](\d{2})\s*(?:WIB\s*)?(?:[-–—]|s\.?\s*d\.?)\s*selesai',
      caseSensitive: false,
    ).firstMatch(widget.doc.eventTime);
    if (untilDoneMatch != null) {
      final sh = int.tryParse(untilDoneMatch.group(1)!) ?? 8;
      final sm = int.tryParse(untilDoneMatch.group(2)!) ?? 0;
      if (sh <= 23 && sm <= 59) {
        _startTime = TimeOfDay(hour: sh, minute: sm);
        _untilDone = true;
      }
    } else {
      final range = ScheduleValidator.parseTimeRangeMinutes(widget.doc.eventTime);
      if (range != null) {
        _startTime =
            TimeOfDay(hour: range.start ~/ 60, minute: range.start % 60);
        _endTime = TimeOfDay(hour: range.end ~/ 60, minute: range.end % 60);
      }
    }
    final sanitizedContact =
        PhoneUtils.sanitizeDigits(widget.doc.contactPerson);
    _contactCtrl = TextEditingController(
      text: sanitizedContact.length > 15
          ? sanitizedContact.substring(0, 15)
          : sanitizedContact,
    );
  }

  void _syncEditTimeText() {
    _timeCtrl.text = ScheduleValidator.formatTimeRangeWib(
      startHour: _startTime.hour,
      startMinute: _startTime.minute,
      endHour: _untilDone ? null : _endTime.hour,
      endMinute: _untilDone ? null : _endTime.minute,
      untilDone: _untilDone,
    );
  }

  Future<void> _pickModalDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = (_selectedDate != null && !_selectedDate!.isBefore(today))
        ? _selectedDate!
        : today.add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Pilih Tanggal Pelaksanaan',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
      _dateCtrl.text = ScheduleValidator.formatCalendarDateID(picked);
      _modalError = null;
    });
  }

  Future<void> _pickModalTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      helpText: isStart ? 'Jam Mulai (WIB)' : 'Jam Selesai (WIB)',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _syncEditTimeText();
      _modalError = null;
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _eventCtrl.dispose();
    _locCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Perbaiki & Ajukan Ulang Surat',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                _editField('Perihal Surat', _titleCtrl),
                _editField('Nama Kegiatan', _eventCtrl),
                _editField('Lokasi / Gedung FT', _locCtrl),
                _editField(
                  'Tanggal Kegiatan (Kalender)',
                  _dateCtrl,
                  readOnly: true,
                  onTap: _pickModalDate,
                  suffixIcon: const Icon(Icons.calendar_today, size: 15),
                  validator: (v) {
                    final check =
                        ScheduleValidator.validateStrictCalendarDate(v ?? '');
                    return check.ok ? null : check.message;
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Waktu Pelaksanaan (24 Jam)',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickModalTime(isStart: true),
                              icon: const Icon(Icons.access_time, size: 14),
                              label: Text(
                                '${_startTime.hour.toString().padLeft(2, '0')}.${_startTime.minute.toString().padLeft(2, '0')} WIB',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text('-', style: TextStyle(fontSize: 12)),
                          ),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _untilDone
                                  ? null
                                  : () => _pickModalTime(isStart: false),
                              icon: const Icon(Icons.access_time, size: 14),
                              label: Text(
                                _untilDone
                                    ? 'Selesai'
                                    : '${_endTime.hour.toString().padLeft(2, '0')}.${_endTime.minute.toString().padLeft(2, '0')} WIB',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _untilDone = !_untilDone;
                            _syncEditTimeText();
                            _modalError = null;
                          });
                        },
                        child: Row(
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: Checkbox(
                                value: _untilDone,
                                onChanged: (v) {
                                  setState(() {
                                    _untilDone = v ?? false;
                                    _syncEditTimeText();
                                    _modalError = null;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                's.d. selesai',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_modalError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.sealRed.withValues(alpha: 0.08),
                        border: Border.all(
                            color: AppTheme.sealRed.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _modalError!,
                        style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.sealRed,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                _editField(
                  'Contact Person (WhatsApp)',
                  _contactCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: PhoneUtils.whatsAppInputFormatters,
                  validator: PhoneUtils.validateWhatsAppField,
                  hintText: '6285184709553 / 085184709553',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          if (!_formKey.currentState!.validate()) return;
                          final formalCheck =
                              ScheduleValidator.validateFormalLetterFields(
                            title: _titleCtrl.text.trim(),
                            eventName: _eventCtrl.text.trim(),
                            destination: widget.doc.destination,
                            location: _locCtrl.text.trim(),
                            borrowedItems: widget.doc.borrowedItems,
                          );
                          if (!formalCheck.ok) {
                            setState(() => _modalError = formalCheck.message);
                            return;
                          }
                          final scheduleCheck =
                              ScheduleValidator.validateEventSchedule(
                            _dateCtrl.text.trim(),
                            _timeCtrl.text.trim(),
                            letterDate: widget.doc.createdAt,
                          );
                          if (!scheduleCheck.ok) {
                            setState(
                                () => _modalError = scheduleCheck.message);
                            return;
                          }
                          final normalizedContact =
                              PhoneUtils.normalizeWhatsAppNumber(
                                  _contactCtrl.text);
                          widget.onSave({
                            'title': _titleCtrl.text.trim(),
                            'eventName': _eventCtrl.text.trim(),
                            'location': _locCtrl.text.trim(),
                            'eventDate': _dateCtrl.text.trim(),
                            'eventTime': _timeCtrl.text.trim(),
                            'contactPerson': normalizedContact,
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.sealGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text(
                          'Simpan & Ajukan Ulang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _editField(
    String label,
    TextEditingController ctrl, {
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    String? hintText,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: ctrl,
        readOnly: readOnly,
        onTap: onTap,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator ??
            (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 12),
          floatingLabelStyle: const TextStyle(fontSize: 12),
          hintText: hintText,
          hintStyle: const TextStyle(fontSize: 12),
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          suffixIcon: suffixIcon,
        ),
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}
