import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/models.dart';
import '../state/auth_controller.dart';
import '../state/documents_controller.dart';
import '../state/submission_controller.dart';
import '../theme/app_theme.dart';
import '../utils/identity_validator.dart';
import '../utils/pdf_validator.dart';
import '../utils/phone_utils.dart';
import '../utils/schedule_validator.dart';
import 'review_screen.dart';

class SubmitScreen extends StatefulWidget {
  final void Function()? onSubmitted;
  final bool isTab;

  const SubmitScreen({
    super.key,
    this.onSubmitted,
    this.isTab = false,
  });

  @override
  State<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends State<SubmitScreen> {
  final _formKey = GlobalKey<FormState>();

  String _docType = 'Peminjaman Tempat / Gedung';
  final _destinationCtrl = TextEditingController();
  final _eventNameCtrl = TextEditingController();
  final _docTitleCtrl = TextEditingController();
  late final TextEditingController _secretaryNameCtrl;
  late final TextEditingController _secretaryNimCtrl;
  final _submitterNameCtrl = TextEditingController();
  final _submitterNimCtrl = TextEditingController();
  final _eventDateCtrl = TextEditingController();
  final _eventTimeCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _borrowedItemsCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();

  bool _requiresKetua = false;
  bool _requiresPembina = false;
  String? _draftClientRef;

  DateTime? _selectedEventDate;
  TimeOfDay? _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay? _endTime = const TimeOfDay(hour: 15, minute: 0);
  bool _untilDone = false;

  bool _fileAttached = false;
  String _attachmentName = '';
  int _attachmentSizeBytes = 0;
  String? _attachmentBase64;
  bool _checkedAvailabilityOnce = false;

  final _docTypes = const [
    'Peminjaman Tempat / Gedung',
    'Peminjaman Fasilitas / Alat',
    'Permohonan Izin Kegiatan',
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _secretaryNameCtrl = TextEditingController(
      text: (user != null && user.role == 'sekretaris') ? user.name : '',
    );
    _secretaryNimCtrl = TextEditingController(
      text: (user != null && user.role == 'sekretaris') ? user.idNum : '',
    );
    _syncStructuredTimeToController();
  }

  @override
  void dispose() {
    _destinationCtrl.dispose();
    _eventNameCtrl.dispose();
    _docTitleCtrl.dispose();
    _secretaryNameCtrl.dispose();
    _secretaryNimCtrl.dispose();
    _submitterNameCtrl.dispose();
    _submitterNimCtrl.dispose();
    _eventDateCtrl.dispose();
    _eventTimeCtrl.dispose();
    _locationCtrl.dispose();
    _borrowedItemsCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  String _regPreviewText() {
    final now = DateTime.now();
    final roman = ScheduleValidator.romanMonths[(now.month - 1).clamp(0, 11)];
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    return 'Format Nomor: XXX/E/$code/HIMATIF/UNTIDAR/$roman/${now.year}';
  }

  void _syncStructuredTimeToController() {
    if (_startTime == null) {
      _eventTimeCtrl.text = '';
      return;
    }
    if (_untilDone) {
      _eventTimeCtrl.text = ScheduleValidator.formatTimeRangeWib(
        startHour: _startTime!.hour,
        startMinute: _startTime!.minute,
        untilDone: true,
      );
      return;
    }
    if (_endTime == null) {
      _eventTimeCtrl.text = '';
      return;
    }
    _eventTimeCtrl.text = ScheduleValidator.formatTimeRangeWib(
      startHour: _startTime!.hour,
      startMinute: _startTime!.minute,
      endHour: _endTime!.hour,
      endMinute: _endTime!.minute,
    );
  }

  void _syncPickersFromRaw(String rawDate, String rawTime) {
    _selectedEventDate = ScheduleValidator.parseFirstDate(rawDate);
    final untilDoneMatch = RegExp(
      r'(\d{1,2})[:.](\d{2})\s*(?:WIB\s*)?(?:[-–—]|s\.?\s*d\.?)\s*selesai',
      caseSensitive: false,
    ).firstMatch(rawTime);
    if (untilDoneMatch != null) {
      final sh = int.tryParse(untilDoneMatch.group(1)!) ?? 8;
      final sm = int.tryParse(untilDoneMatch.group(2)!) ?? 0;
      if (sh <= 23 && sm <= 59) {
        _startTime = TimeOfDay(hour: sh, minute: sm);
        _untilDone = true;
        return;
      }
    }
    final range = ScheduleValidator.parseTimeRangeMinutes(rawTime);
    if (range != null) {
      _untilDone = false;
      _startTime = TimeOfDay(hour: range.start ~/ 60, minute: range.start % 60);
      _endTime = TimeOfDay(hour: range.end ~/ 60, minute: range.end % 60);
    }
  }

  Future<void> _pickEventDate(SubmissionController subCtrl) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = (_selectedEventDate != null && !_selectedEventDate!.isBefore(today))
        ? _selectedEventDate!
        : today.add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Pilih Tanggal Pelaksanaan Kegiatan',
    );
    if (picked == null || !mounted) return;
    subCtrl.clearFieldError('eventDate');
    setState(() {
      _selectedEventDate = picked;
      _eventDateCtrl.text = ScheduleValidator.formatCalendarDateID(picked);
    });
    _checkRoomSlots();
  }

  Future<void> _pickEventTime(
    SubmissionController subCtrl, {
    required bool isStart,
  }) async {
    final initial = isStart
        ? (_startTime ?? const TimeOfDay(hour: 8, minute: 0))
        : (_endTime ?? const TimeOfDay(hour: 15, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Pilih Jam Mulai (WIB)' : 'Pilih Jam Selesai (WIB)',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    subCtrl.clearFieldError('eventTime');
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _syncStructuredTimeToController();
    });
  }

  Future<void> _pickPdfFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final pdfCheck = validatePdfBytes(bytes, file.name);
      if (!pdfCheck.ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(pdfCheck.message),
            backgroundColor: AppTheme.sealRed,
          ),
        );
        return;
      }
      if (!mounted) return;
      context.read<SubmissionController>().clearFieldError('attachment');
      setState(() {
        _fileAttached = true;
        _attachmentName = file.name;
        _attachmentSizeBytes = bytes.length;
        _attachmentBase64 = base64Encode(bytes);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berkas "${file.name}" siap diunggah.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Gagal memilih berkas PDF. Pastikan izin akses berkas diizinkan.'),
          backgroundColor: AppTheme.sealRed,
        ),
      );
    }
  }

  void _applyTemplate(String type) {
    context.read<SubmissionController>().clearAllErrors();
    setState(() {
      if (type == 'gedung') {
        _docType = 'Peminjaman Tempat / Gedung';
        _destinationCtrl.text =
            'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas';
        _eventNameCtrl.text =
            'Peningkatan Kompetensi Mahasiswa DigitalWave 2026';
        _locationCtrl.text = 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _borrowedItemsCtrl.text =
            'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _eventDateCtrl.text = ScheduleValidator.formatUpcomingDateID(14);
        _eventTimeCtrl.text = '08.00 - 15.00 WIB';
        _syncPickersFromRaw(_eventDateCtrl.text, _eventTimeCtrl.text);
      } else if (type == 'sound') {
        _docType = 'Peminjaman Fasilitas / Alat';
        _destinationCtrl.text =
            'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon';
        _eventNameCtrl.text =
            'Peningkatan Kompetensi Mahasiswa DigitalWave 2026';
        _locationCtrl.text = 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _borrowedItemsCtrl.text =
            'Sound system portable dan 2 buah mikrofon kabel FT';
        _eventDateCtrl.text = ScheduleValidator.formatUpcomingDateID(21);
        _eventTimeCtrl.text = '08.00 - 15.00 WIB';
        _syncPickersFromRaw(_eventDateCtrl.text, _eventTimeCtrl.text);
      } else if (type == 'seminar') {
        _docType = 'Permohonan Izin Kegiatan';
        _destinationCtrl.text =
            'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Izin Workshop Cloud & DevOps 2026';
        _eventNameCtrl.text = 'HIMATIF DevConnect 2026';
        _locationCtrl.text = 'Auditorium Gedung FT 01 Lantai 3';
        _borrowedItemsCtrl.text =
            'Izin kegiatan, keamanan satpam, dan auditorium FT 01';
        _eventDateCtrl.text = ScheduleValidator.formatUpcomingDateID(7);
        _eventTimeCtrl.text = '08.00 - 15.00 WIB';
        _syncPickersFromRaw(_eventDateCtrl.text, _eventTimeCtrl.text);
      }
    });
    _checkRoomSlots();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Template isian surat diterapkan.')),
    );
  }

  Future<void> _checkRoomSlots() async {
    setState(() => _checkedAvailabilityOnce = true);
    await context.read<SubmissionController>().checkAvailability(
          location: _locationCtrl.text,
          eventDate: _eventDateCtrl.text,
        );
  }

  Future<void> _loadPendingDraftToForm(String clientRef) async {
    final draft =
        await context.read<SubmissionController>().takeDraftForEdit(clientRef);
    if (!mounted || draft == null) return;
    setState(() {
      _draftClientRef = null;
      _docType = _docTypes.contains(draft.type) ? draft.type : _docTypes.first;
      _destinationCtrl.text = draft.destination;
      _eventNameCtrl.text = draft.eventName;
      _docTitleCtrl.text = draft.title;
      _secretaryNameCtrl.text = draft.secretaryName;
      _secretaryNimCtrl.text = draft.secretaryNim;
      _submitterNameCtrl.text = draft.submitterName;
      _submitterNimCtrl.text = draft.submitterNim;
      _eventDateCtrl.text = draft.eventDate;
      _eventTimeCtrl.text = draft.eventTime;
      _syncPickersFromRaw(draft.eventDate, draft.eventTime);
      _locationCtrl.text = draft.location;
      _borrowedItemsCtrl.text = draft.borrowedItems;
      _contactCtrl.text = draft.contactPerson;
      _requiresKetua = draft.requiresKetua;
      _requiresPembina = draft.requiresPembina;
      _fileAttached = draft.attachmentName.isNotEmpty;
      _attachmentName = draft.attachmentName;
      _attachmentSizeBytes = draft.attachmentSizeBytes ?? 0;
      _attachmentBase64 = draft.attachmentBase64;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'Draf dimuat ke formulir. Silakan perbaiki jadwal/isian lalu kirim ulang.'),
      ),
    );
  }

  Future<void> _syncOfflineQueueNow() async {
    final subCtrl = context.read<SubmissionController>();
    final docsCtrl = context.read<DocumentsController>();
    final report = await subCtrl.syncPending();
    if (!mounted || report == null) return;
    if (report.sent > 0) {
      await docsCtrl.load();
    }
    if (!mounted) return;
    final Color bg = report.offline
        ? AppTheme.sealAmber
        : (report.failed > 0 ? AppTheme.sealRed : AppTheme.sealGreen);
    final String summary = report.offline
        ? 'Masih offline. ${report.remaining} pengajuan tetap tersimpan di antrean.'
        : 'Sinkron selesai: ${report.sent} terkirim, ${report.failed} ditolak, ${report.remaining} tersisa.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(summary), backgroundColor: bg),
    );
  }

  void _clearForm() {
    context.read<SubmissionController>().clearAllErrors();
    setState(() {
      _draftClientRef = null;
      _destinationCtrl.clear();
      _eventNameCtrl.clear();
      _docTitleCtrl.clear();
      _submitterNameCtrl.clear();
      _submitterNimCtrl.clear();
      _eventDateCtrl.clear();
      _eventTimeCtrl.clear();
      _locationCtrl.clear();
      _borrowedItemsCtrl.clear();
      _contactCtrl.clear();
      _requiresKetua = false;
      _requiresPembina = false;
      _fileAttached = false;
      _attachmentName = '';
      _attachmentSizeBytes = 0;
      _attachmentBase64 = null;
      _checkedAvailabilityOnce = false;
    });
  }

  Future<void> _submit() async {
    final auth = context.read<AuthController>();
    final subCtrl = context.read<SubmissionController>();
    final docsCtrl = context.read<DocumentsController>();

    final user = auth.user;
    if (user == null ||
        (user.role != 'sekretaris' && user.role != 'ketua_pelaksana')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Silakan masuk dengan akun Sekretaris atau Ketua Pelaksana untuk mengajukan surat.'),
          backgroundColor: AppTheme.sealAmber,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;
    if (!_fileAttached || _attachmentName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Harap lampirkan berkas PDF surat permohonan terlebih dahulu.'),
          backgroundColor: AppTheme.sealAmber,
        ),
      );
      return;
    }

    final identityCheck = IdentityValidator.validateSubmissionIdentities(
      secretaryName: _secretaryNameCtrl.text.trim(),
      secretaryNim: _secretaryNimCtrl.text.trim(),
      submitterName: _submitterNameCtrl.text.trim(),
      submitterNim: _submitterNimCtrl.text.trim(),
      activeUser: user,
    );
    if (!identityCheck.ok) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: const Text(
            'Identitas Penanda Tangan Tidak Sesuai',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.sealRed,
            ),
          ),
          content: Text(
            identityCheck.message,
            style: const TextStyle(fontSize: 12, height: 1.45),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.navy900,
                foregroundColor: Colors.white,
              ),
              child: const Text('Perbaiki Data'),
            ),
          ],
        ),
      );
      return;
    }

    final destValue = _destinationCtrl.text.trim().isNotEmpty
        ? _destinationCtrl.text.trim()
        : 'Yth. Dekan Fakultas Teknik di Universitas Tidar';
    final formalCheck = ScheduleValidator.validateFormalLetterFields(
      title: _docTitleCtrl.text.trim(),
      eventName: _eventNameCtrl.text.trim(),
      destination: destValue,
      location: _locationCtrl.text.trim(),
      borrowedItems: _borrowedItemsCtrl.text.trim(),
    );
    if (!formalCheck.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(formalCheck.message),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      return;
    }

    final scheduleCheck = ScheduleValidator.validateEventSchedule(
      _eventDateCtrl.text.trim(),
      _eventTimeCtrl.text.trim(),
    );
    if (!scheduleCheck.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(scheduleCheck.message),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      return;
    }

    final normalizedContact =
        PhoneUtils.normalizeWhatsAppNumber(_contactCtrl.text);
    _contactCtrl.text = normalizedContact;

    final now = DateTime.now();
    final roman = ScheduleValidator.romanMonths[(now.month - 1).clamp(0, 11)];
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    final existingDocs = context.read<DocumentsController>().currentDocs;
    final subTag = String.fromCharCode(97 + (now.millisecond % 26));
    var seqNum = ((now.millisecondsSinceEpoch ~/ 1000) % 900) + 100;
    var newReg = ScheduleValidator.formatCompactRegNumber(
      '${seqNum.toString().padLeft(3, '0')}.$subTag/E/$code/HIMATIF/UNTIDAR/$roman/${now.year}',
    );
    while (existingDocs.any((d) =>
        ScheduleValidator.normalizeRegNumberKey(d.regNumber) ==
        ScheduleValidator.normalizeRegNumberKey(newReg))) {
      seqNum = ((seqNum + 1) % 900) + 100;
      newReg = ScheduleValidator.formatCompactRegNumber(
        '${seqNum.toString().padLeft(3, '0')}.$subTag/E/$code/HIMATIF/UNTIDAR/$roman/${now.year}',
      );
    }
    final dupLocal = existingDocs.any(
      (d) =>
          ScheduleValidator.normalizeRegNumberKey(d.regNumber) ==
          ScheduleValidator.normalizeRegNumberKey(newReg),
    );
    if (dupLocal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Nomor surat "$newReg" sudah terdaftar.'),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      return;
    }

    final draft = SubmissionDraft(
      clientRef: _draftClientRef,
      regNumber: newReg,
      title: _docTitleCtrl.text.trim(),
      type: _docType,
      eventName: _eventNameCtrl.text.trim(),
      destination: _destinationCtrl.text.trim().isNotEmpty
          ? _destinationCtrl.text.trim()
          : 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      location: _locationCtrl.text.trim(),
      borrowedItems: _borrowedItemsCtrl.text.trim(),
      eventDate: _eventDateCtrl.text.trim(),
      eventTime: _eventTimeCtrl.text.trim(),
      submitterName:
          identityCheck.canonicalSubmitter?.name ?? _submitterNameCtrl.text.trim(),
      submitterNim:
          identityCheck.canonicalSubmitter?.idNum ?? _submitterNimCtrl.text.trim(),
      secretaryName:
          identityCheck.canonicalSecretary?.name ?? _secretaryNameCtrl.text.trim(),
      secretaryNim:
          identityCheck.canonicalSecretary?.idNum ?? _secretaryNimCtrl.text.trim(),
      contactPerson: normalizedContact,
      requiresKetua: _requiresKetua,
      requiresPembina: _requiresPembina,
      attachmentName: _attachmentName,
      attachmentSizeBytes: _attachmentSizeBytes,
      attachmentBase64: _attachmentBase64,
    );
    _draftClientRef = draft.clientRef;

    final feedback = await subCtrl.submit(draft);
    if (!mounted || feedback == null) return;

    if (feedback.isError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(feedback.message),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      return;
    }

    final outcome = feedback.outcome!;
    final savedDoc = feedback.document!;
    _clearForm();

    if (outcome == SubmitOutcome.created ||
        outcome == SubmitOutcome.alreadyRecorded) {
      docsCtrl.prependOrReplaceLocal(savedDoc);
    }

    final snackBg = outcome == SubmitOutcome.queued
        ? AppTheme.sealAmber
        : AppTheme.sealGreen;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(feedback.message),
        backgroundColor: snackBg,
      ),
    );

    if (outcome != SubmitOutcome.queued) {
      widget.onSubmitted?.call();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewScreen(doc: savedDoc),
        ),
      );
    }
  }

  Widget _responsivePair(bool isWide, Widget first, Widget second) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        first,
        const SizedBox(height: 12),
        second,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final subCtrl = context.watch<SubmissionController>();
    final role = auth.currentRole;
    final canSubmit = role == 'sekretaris' || role == 'ketua_pelaksana';

    final body = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 520;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Formulir Pengajuan Surat & Perizinan FT',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navy900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ajukan permohonan peminjaman gedung/kelas FT 03, fasilitas alat, atau izin kegiatan resmi ke Dekanat FT UNTIDAR.',
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 14),

                    if (subCtrl.pending.isNotEmpty) ...[
                      _buildOfflineQueueCard(subCtrl),
                      const SizedBox(height: 14),
                    ],

                    if (auth.loggedIn && !canSubmit)
                      Container(
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.sealAmberBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppTheme.sealAmberBorder, width: 1.5),
                        ),
                        child: Text(
                          'Akun Anda masuk sebagai ${auth.activeProfile.roleLabel}. Pembuatan pengajuan baru khusus untuk akun Sekretaris Panitia atau Ketua Pelaksana.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF92400E),
                            height: 1.4,
                          ),
                        ),
                      ),

                    // Template quick-fill box
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'CONTOH ISIAN CEPAT (OPSIONAL):',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textSecondary,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _clearForm,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(44, 36),
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                child: const Text('Kosongkan Form',
                                    style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _templatePill('Pinjam Gedung FT 03', 'gedung'),
                              _templatePill('Pinjam Sound & Mikrofon', 'sound'),
                              _templatePill('Izin Kegiatan Ormawa', 'seminar'),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Kategori Surat Permohonan *'),
                              DropdownButtonFormField<String>(
                                initialValue: _docType,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(6)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                ),
                                items: _docTypes
                                    .map((t) => DropdownMenuItem(
                                        value: t,
                                        child: Text(t,
                                            style:
                                                const TextStyle(fontSize: 13))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _docType = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                      color: const Color(0xFFBAE6FD)),
                                ),
                                child: Text(
                                  _regPreviewText(),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: Color(0xFF0369A1),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _field(
                                _destinationCtrl,
                                'Tujuan Surat (Kepada Yth.) *',
                                fieldErrorKey: 'destination',
                                subCtrl: subCtrl,
                                hintText:
                                    'Mis. Yth. Dekan Fakultas Teknik di Universitas Tidar',
                              ),
                              const SizedBox(height: 12),
                              _field(
                                _eventNameCtrl,
                                'Nama Program Kerja / Kegiatan *',
                                fieldErrorKey: 'eventName',
                                subCtrl: subCtrl,
                                hintText: 'Mis. Workshop Cloud HIMATIF 2026',
                              ),
                              const SizedBox(height: 12),
                              _field(
                                _docTitleCtrl,
                                'Perihal Surat *',
                                fieldErrorKey: 'title',
                                subCtrl: subCtrl,
                                hintText:
                                    'Mis. Permohonan Peminjaman Ruang Kelas FT 03',
                              ),
                              const SizedBox(height: 12),
                              _responsivePair(
                                isWide,
                                _field(
                                  _secretaryNameCtrl,
                                  'Sekretaris Panitia (Penyusun) *',
                                  fieldErrorKey: 'secretaryName',
                                  subCtrl: subCtrl,
                                  hintText: 'Nama lengkap sekretaris',
                                ),
                                _field(
                                  _secretaryNimCtrl,
                                  'NPM Sekretaris (10 Digit) *',
                                  fieldErrorKey: 'secretaryNim',
                                  subCtrl: subCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  hintText: '2420506041',
                                  validator: _validateNpm,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _responsivePair(
                                isWide,
                                _field(
                                  _submitterNameCtrl,
                                  'Ketua Pelaksana Kegiatan *',
                                  fieldErrorKey: 'submitterName',
                                  subCtrl: subCtrl,
                                  hintText: 'Nama lengkap ketua pelaksana',
                                ),
                                _field(
                                  _submitterNimCtrl,
                                  'NPM Ketua Pelaksana (10 Digit) *',
                                  fieldErrorKey: 'submitterNim',
                                  subCtrl: subCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  hintText: '2505060012',
                                  validator: _validateNpm,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _responsivePair(
                                isWide,
                                _field(
                                  _eventDateCtrl,
                                  'Hari & Tanggal Pelaksanaan (Kalender) *',
                                  fieldErrorKey: 'eventDate',
                                  subCtrl: subCtrl,
                                  readOnly: true,
                                  onTap: () => _pickEventDate(subCtrl),
                                  suffixIcon:
                                      const Icon(Icons.calendar_today, size: 16),
                                  hintText: 'Ketuk untuk pilih tanggal kalender',
                                  helperText:
                                      'Nama hari otomatis mengikuti kalender nyata',
                                  validator: (v) {
                                    final check = ScheduleValidator
                                        .validateStrictCalendarDate(v ?? '');
                                    return check.ok ? null : check.message;
                                  },
                                ),
                                _buildStructuredTimeSelector(subCtrl),
                              ),
                              const SizedBox(height: 12),
                              _field(
                                _locationCtrl,
                                'Tempat / Ruangan yang Dipinjam *',
                                fieldErrorKey: 'location',
                                subCtrl: subCtrl,
                                hintText:
                                    'Mis. Gedung FT 03 Ruang Kelas E.03.3.04',
                              ),
                              const SizedBox(height: 8),
                              _buildAvailabilityBar(subCtrl),
                              const SizedBox(height: 12),
                              _responsivePair(
                                isWide,
                                _field(
                                  _borrowedItemsCtrl,
                                  'Rincian Fasilitas / Ruang *',
                                  fieldErrorKey: 'borrowedItems',
                                  subCtrl: subCtrl,
                                  hintText:
                                      'Mis. 2 ruang kelas + proyektor + sound',
                                ),
                                _field(
                                  _contactCtrl,
                                  'Contact Person Panitia (WhatsApp) *',
                                  fieldKey: const Key('whatsapp_field'),
                                  fieldErrorKey: 'contactPerson',
                                  subCtrl: subCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters:
                                      PhoneUtils.whatsAppInputFormatters,
                                  validator: PhoneUtils.validateWhatsAppField,
                                  hintText: '6285184709553',
                                  helperText:
                                      '10-15 digit angka (awal 08 otomatis jadi 628)',
                                ),
                              ),
                              const SizedBox(height: 12),
                              Material(
                                color: const Color(0xFFF8FAFC),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: const BorderSide(
                                      color: AppTheme.borderLight),
                                ),
                                child: Column(
                                  children: [
                                    SwitchListTile(
                                      value: _requiresKetua,
                                      onChanged: (v) =>
                                          setState(() => _requiresKetua = v),
                                      title: const Text(
                                        'Sertakan Ketua HIMATIF (Naufal Miftakhul)',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700),
                                      ),
                                      subtitle: const Text(
                                        'Nonaktifkan jika surat tidak mencantumkan Ketua HIMATIF.',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 2),
                                    ),
                                    const Divider(height: 1),
                                    SwitchListTile(
                                      value: _requiresPembina,
                                      onChanged: (v) =>
                                          setState(() => _requiresPembina = v),
                                      title: const Text(
                                        'Sertakan Wakil Dekan FT (Dr. Sigit Iswahyudi)',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700),
                                      ),
                                      subtitle: const Text(
                                        'Nonaktifkan jika surat tidak mencantumkan Wakil Dekan / Dr. Sigit.',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              _label(
                                  'Lampiran Berkas PDF Surat Resmi (Maks. 5 MB) *'),
                              InkWell(
                                onTap: _pickPdfFile,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 20, horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: _fileAttached
                                        ? AppTheme.sealGreenBg
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color:
                                          subCtrl.fieldErrors['attachment'] !=
                                                  null
                                              ? AppTheme.sealRed
                                              : (_fileAttached
                                                  ? AppTheme.sealGreenBorder
                                                  : AppTheme.borderStrong),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        _fileAttached
                                            ? Icons.check_circle
                                            : Icons.upload_file_outlined,
                                        size: 34,
                                        color: _fileAttached
                                            ? AppTheme.sealGreen
                                            : AppTheme.textSecondary,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _fileAttached
                                            ? 'Berkas PDF Siap Diunggah'
                                            : 'Pilih Dokumen PDF Surat Permohonan',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13),
                                      ),
                                      const SizedBox(height: 4),
                                      if (_fileAttached) ...[
                                        Text(
                                          '$_attachmentName (${_formatBytes(_attachmentSizeBytes)})',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.untidarBlue,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            SizedBox(
                                              height: 44,
                                              child: OutlinedButton.icon(
                                                onPressed: _pickPdfFile,
                                                icon: const Icon(
                                                    Icons.swap_horiz,
                                                    size: 16),
                                                label: const Text('Ganti PDF'),
                                              ),
                                            ),
                                            SizedBox(
                                              height: 44,
                                              child: OutlinedButton.icon(
                                                onPressed: () => setState(() {
                                                  _fileAttached = false;
                                                  _attachmentName = '';
                                                  _attachmentSizeBytes = 0;
                                                  _attachmentBase64 = null;
                                                }),
                                                icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 16,
                                                    color: AppTheme.sealRed),
                                                label: const Text(
                                                  'Hapus',
                                                  style: TextStyle(
                                                      color: AppTheme.sealRed),
                                                ),
                                                style: OutlinedButton.styleFrom(
                                                  side: const BorderSide(
                                                      color: Color(0xFFFCA5A5)),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ] else ...[
                                        const Text(
                                          'Wajib lampirkan file .pdf bertandatangan/berkop resmi',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textSecondary),
                                        ),
                                        const SizedBox(height: 10),
                                        SizedBox(
                                          height: 44,
                                          child: OutlinedButton.icon(
                                            onPressed: _pickPdfFile,
                                            icon: const Icon(Icons.attach_file,
                                                size: 16),
                                            label: const Text(
                                                'Pilih Berkas PDF dari Perangkat'),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              if (subCtrl.fieldErrors['attachment'] !=
                                  null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  subCtrl.fieldErrors['attachment']!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.sealRed,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      onPressed: subCtrl.submitting
                                          ? null
                                          : () {
                                              if (widget.isTab) {
                                                widget.onSubmitted?.call();
                                              } else if (Navigator.canPop(
                                                  context)) {
                                                Navigator.pop(context);
                                              }
                                            },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.textSecondary,
                                        side: const BorderSide(
                                            color: AppTheme.borderStrong),
                                      ),
                                      child: const Text('Batal'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 48,
                                      child: ElevatedButton(
                                        onPressed:
                                            (subCtrl.submitting || !canSubmit)
                                                ? null
                                                : _submit,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.navy900,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8)),
                                        ),
                                        child: subCtrl.submitting
                                            ? const Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  SizedBox(width: 10),
                                                  Text(
                                                    'Mengirim...',
                                                    style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700),
                                                  ),
                                                ],
                                              )
                                            : const Text(
                                                'Daftarkan Surat Resmi',
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight:
                                                        FontWeight.w700),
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
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    if (widget.isTab) {
      return Container(color: AppTheme.bgCanvas, child: body);
    }

    return Scaffold(
      backgroundColor: AppTheme.bgCanvas,
      appBar: AppBar(
        title: const Text('Buat Surat Baru'),
        leading: BackButton(onPressed: () => Navigator.pop(context)),
      ),
      body: body,
    );
  }

  Widget _buildAvailabilityBar(SubmissionController subCtrl) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_available_outlined,
                  size: 16, color: AppTheme.navy900),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Cek ketersediaan slot ruangan sebelum mengirim',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: subCtrl.checkingSlots ? null : _checkRoomSlots,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 38),
                ),
                child: Text(
                  subCtrl.checkingSlots ? 'Memeriksa...' : 'Cek Slot',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (subCtrl.busySlots.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...subCtrl.busySlots.take(3).map(
                  (slot) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Sudah dipesan: ${slot.eventDate} • ${slot.eventTime} (${slot.regNumber})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ),
          ] else if (_checkedAvailabilityOnce &&
              _locationCtrl.text.trim().length >= 3 &&
              !subCtrl.checkingSlots) ...[
            const SizedBox(height: 4),
            const Text(
              'Belum ada jadwal peminjaman bentrok pada ruangan & tanggal tersebut.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.sealGreen,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOfflineQueueCard(SubmissionController subCtrl) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sync_problem_outlined,
                    size: 18, color: AppTheme.navy900),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Antrean Offline (${subCtrl.pendingCount})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy900,
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: subCtrl.syncing ? null : _syncOfflineQueueNow,
                    icon: subCtrl.syncing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sync, size: 16),
                    label: Text(
                      subCtrl.syncing ? 'Sinkron...' : 'Sinkronkan',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.navy900,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...subCtrl.pending.map((draft) {
              final hasError =
                  draft.lastError != null && draft.lastError!.isNotEmpty;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      hasError ? const Color(0xFFFEF2F2) : AppTheme.sealAmberBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: hasError
                        ? const Color(0xFFFCA5A5)
                        : AppTheme.sealAmberBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          hasError ? Icons.error_outline : Icons.schedule_send,
                          size: 16,
                          color:
                              hasError ? AppTheme.sealRed : AppTheme.sealAmber,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            draft.title,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navy900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${draft.location} • ${draft.eventDate} (${draft.eventTime})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'client_ref: ${draft.clientRef.substring(0, 8)}...',
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (hasError) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Ditolak server: ${draft.lastError}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (hasError)
                          SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _loadPendingDraftToForm(draft.clientRef),
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text(
                                'Perbaiki & Ajukan Ulang',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        SizedBox(
                          height: 44,
                          child: TextButton.icon(
                            onPressed: () =>
                                subCtrl.discardDraft(draft.clientRef),
                            icon: const Icon(Icons.delete_outline,
                                size: 15, color: AppTheme.sealRed),
                            label: const Text(
                              'Buang dari Antrean',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.sealRed,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  String? _validateNpm(String? v) {
    if (v == null || !RegExp(r'^[0-9]{10}$').hasMatch(v.trim())) {
      return 'NPM wajib 10 digit angka';
    }
    return null;
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  Widget _buildStructuredTimeSelector(SubmissionController subCtrl) {
    String fmtTime(TimeOfDay? t) {
      if (t == null) return '--.--';
      return '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')} WIB';
    }

    final errText = subCtrl.fieldErrors['eventTime'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Waktu Pelaksanaan (Format 24 Jam) *'),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _pickEventTime(subCtrl, isStart: true),
                borderRadius: BorderRadius.circular(6),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Mulai',
                    labelStyle: const TextStyle(fontSize: 11),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    suffixIcon: const Icon(Icons.access_time, size: 15),
                  ),
                  child: Text(
                    fmtTime(_startTime),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: _untilDone
                    ? null
                    : () => _pickEventTime(subCtrl, isStart: false),
                borderRadius: BorderRadius.circular(6),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Selesai',
                    labelStyle: const TextStyle(fontSize: 11),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6)),
                    isDense: true,
                    filled: _untilDone,
                    fillColor: _untilDone ? AppTheme.bgCanvas : null,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    suffixIcon: const Icon(Icons.access_time, size: 15),
                  ),
                  child: Text(
                    _untilDone ? 'Selesai' : fmtTime(_endTime),
                    style: TextStyle(
                      fontSize: 13,
                      color: _untilDone
                          ? AppTheme.textSecondary
                          : AppTheme.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: () {
            subCtrl.clearFieldError('eventTime');
            setState(() {
              _untilDone = !_untilDone;
              _syncStructuredTimeToController();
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
                    subCtrl.clearFieldError('eventTime');
                    setState(() {
                      _untilDone = v ?? false;
                      _syncStructuredTimeToController();
                    });
                  },
                ),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  's.d. selesai (rentang 00.00 - 23.59 WIB)',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
              ),
            ],
          ),
        ),
        if (_eventTimeCtrl.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Format surat: ${_eventTimeCtrl.text}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.navy900,
              ),
            ),
          ),
        if (errText != null && errText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              errText,
              style: const TextStyle(fontSize: 11, color: AppTheme.sealRed),
            ),
          ),
      ],
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
    required String fieldErrorKey,
    required SubmissionController subCtrl,
    Key? fieldKey,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    String? hintText,
    String? helperText,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextFormField(
          key: fieldKey,
          controller: ctrl,
          readOnly: readOnly,
          onTap: onTap,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: (_) => subCtrl.clearFieldError(fieldErrorKey),
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            hintText: hintText,
            helperText: helperText,
            errorText: subCtrl.fieldErrors[fieldErrorKey],
            helperStyle: const TextStyle(fontSize: 11),
            suffixIcon: suffixIcon,
          ),
          style: const TextStyle(fontSize: 13),
          validator: validator ??
              (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
        ),
      ],
    );
  }

  Widget _templatePill(String label, String type) {
    return OutlinedButton(
      onPressed: () => _applyTemplate(type),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        side: const BorderSide(color: AppTheme.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
