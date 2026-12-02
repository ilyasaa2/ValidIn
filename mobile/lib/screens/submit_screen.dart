import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../models/letter_document.dart';
import '../services/local_store.dart';
import '../utils/phone_utils.dart';
import 'review_screen.dart';

class SubmitScreen extends StatefulWidget {
  final LocalStore store;
  final void Function()? onSubmitted;
  final bool isTab;

  const SubmitScreen({
    super.key,
    required this.store,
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

  bool _fileAttached = false;
  String _attachmentName = '';
  int _attachmentSizeBytes = 0;
  String? _attachmentBase64;
  bool _isSubmitting = false;

  final _docTypes = const [
    'Peminjaman Tempat / Gedung',
    'Peminjaman Fasilitas / Alat',
    'Permohonan Izin Kegiatan',
  ];

  @override
  void initState() {
    super.initState();
    final user = widget.store.currentUser;
    _secretaryNameCtrl = TextEditingController(
      text: (user != null && user.role == 'sekretaris') ? user.name : '',
    );
    _secretaryNimCtrl = TextEditingController(
      text: (user != null && user.role == 'sekretaris') ? user.idNum : '',
    );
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

  String _currentIndonesianDate() {
    final now = DateTime.now();
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  String _regPreviewText() {
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    return 'Format Nomor: XXX/E/$code/HIMATIF/UNTIDAR/${DateTime.now().year}';
  }

  Future<void> _pickPdfFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Berkas PDF kosong atau tidak dapat dibaca.'),
            backgroundColor: AppTheme.sealRed,
          ),
        );
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran berkas PDF melebihi batas maksimal 5 MB.'),
            backgroundColor: AppTheme.sealRed,
          ),
        );
        return;
      }
      setState(() {
        _fileAttached = true;
        _attachmentName = file.name;
        _attachmentSizeBytes = bytes.length;
        _attachmentBase64 = base64Encode(bytes);
      });
      if (!mounted) return;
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
    setState(() {
      if (type == 'gedung') {
        _docType = 'Peminjaman Tempat / Gedung';
        _destinationCtrl.text = 'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas';
        _eventNameCtrl.text =
            'Peningkatan Kompetensi Mahasiswa DigitalWave 2026';
        _locationCtrl.text = 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _borrowedItemsCtrl.text =
            'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _eventDateCtrl.text =
            'Minggu dan Sabtu, 27 September dan 3 Oktober 2026';
        _eventTimeCtrl.text = '06.00 - 16.00 WIB';
      } else if (type == 'sound') {
        _docType = 'Peminjaman Fasilitas / Alat';
        _destinationCtrl.text = 'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon';
        _eventNameCtrl.text =
            'Peningkatan Kompetensi Mahasiswa DigitalWave 2026';
        _locationCtrl.text = 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06';
        _borrowedItemsCtrl.text =
            'Sound system portable dan 2 buah mikrofon kabel FT';
        _eventDateCtrl.text =
            'Minggu dan Sabtu, 27 September dan 3 Oktober 2026';
        _eventTimeCtrl.text = '06.00 - 16.00 WIB';
      } else if (type == 'seminar') {
        _docType = 'Permohonan Izin Kegiatan';
        _destinationCtrl.text = 'Yth. Dekan Fakultas Teknik di Universitas Tidar';
        _requiresKetua = true;
        _requiresPembina = true;
        _docTitleCtrl.text =
            'Surat Permohonan Izin Workshop Cloud & DevOps 2026';
        _eventNameCtrl.text = 'HIMATIF DevConnect 2026';
        _locationCtrl.text = 'Auditorium Gedung FT 01 Lantai 3';
        _borrowedItemsCtrl.text =
            'Izin kegiatan, keamanan satpam, dan auditorium FT 01';
        _eventDateCtrl.text = 'Sabtu, 7 November 2026';
        _eventTimeCtrl.text = '08.00 - 15.00 WIB';
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Template isian surat diterapkan.')),
    );
  }

  void _clearForm() {
    setState(() {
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
    });
  }

  Future<void> _submit() async {
    final user = widget.store.currentUser;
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
          content:
              Text('Harap lampirkan berkas PDF surat permohonan terlebih dahulu.'),
          backgroundColor: AppTheme.sealAmber,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final normalizedContact =
        PhoneUtils.normalizeWhatsAppNumber(_contactCtrl.text);
    _contactCtrl.text = normalizedContact;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    final seqSuffix = (nowMs % 10000).toString().padLeft(4, '0');
    final newId = 'DOC-UNTIDAR-${nowMs.toRadixString(36).toUpperCase()}';
    final newReg =
        '$seqSuffix/E/$code/HIMATIF/UNTIDAR/${DateTime.now().year}';

    final localDoc = LetterDocument(
      id: newId,
      regNumber: newReg,
      title: _docTitleCtrl.text.trim(),
      type: _docType,
      eventName: _eventNameCtrl.text.trim(),
      destination: _destinationCtrl.text.trim().isNotEmpty
          ? _destinationCtrl.text.trim()
          : 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      location: _locationCtrl.text.trim(),
      eventDate: _eventDateCtrl.text.trim(),
      eventTime: _eventTimeCtrl.text.trim(),
      submitterName: _submitterNameCtrl.text.trim(),
      submitterNim: _submitterNimCtrl.text.trim(),
      secretaryName: _secretaryNameCtrl.text.trim(),
      secretaryNim: _secretaryNimCtrl.text.trim(),
      borrowedItems: _borrowedItemsCtrl.text.trim(),
      contactPerson: normalizedContact,
      requiresKetua: _requiresKetua,
      requiresPembina: _requiresPembina,
      status: 'menunggu_pelaksana',
      createdAt: _currentIndonesianDate(),
      qrToken: '',
      dispositionNote: '',
      attachmentName: _attachmentName,
      attachmentSizeBytes: _attachmentSizeBytes,
      hasAttachmentFile: _attachmentBase64 != null,
      secretaryApproval: ApprovalStage(
        by: _secretaryNameCtrl.text.trim(),
        npmOrNip: _secretaryNimCtrl.text.trim(),
        at: _currentIndonesianDate(),
      ),
    );

    final result = await widget.store.submitDoc(localDoc, {
      'regNumber': newReg,
      'title': localDoc.title,
      'type': localDoc.type,
      'eventName': localDoc.eventName,
      'destination': localDoc.destination,
      'location': localDoc.location,
      'borrowedItems': localDoc.borrowedItems,
      'eventDate': localDoc.eventDate,
      'eventTime': localDoc.eventTime,
      'submitterName': localDoc.submitterName,
      'submitterNim': localDoc.submitterNim,
      'secretaryName': localDoc.secretaryName,
      'secretaryNim': localDoc.secretaryNim,
      'contactPerson': localDoc.contactPerson,
      'requiresKetua': _requiresKetua,
      'requiresPembina': _requiresPembina,
      'attachmentName': _attachmentName,
      'attachmentSizeBytes': _attachmentSizeBytes,
      if (_attachmentBase64 != null) 'attachmentBase64': _attachmentBase64,
    });

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!result.isOk || result.data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              result.errorMessage ?? 'Gagal mengirim surat permohonan ke server.'),
          backgroundColor: AppTheme.sealRed,
        ),
      );
      return;
    }

    final savedDoc = result.data!;
    _clearForm();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Surat resmi berhasil didaftarkan ke server ValidIn!'),
        backgroundColor: AppTheme.sealGreen,
      ),
    );

    widget.onSubmitted?.call();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewScreen(doc: savedDoc, store: widget.store),
      ),
    );
  }

  Widget _responsivePair(
      bool isWide, Widget first, Widget second) {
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
    final role = widget.store.currentRole;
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

                    if (widget.store.isAuthenticated && !canSubmit)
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
                          'Akun Anda masuk sebagai ${widget.store.getProfile(role).roleLabel}. Pembuatan pengajuan baru khusus untuk akun Sekretaris Panitia atau Ketua Pelaksana.',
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
                              const Text(
                                'CONTOH ISIAN CEPAT (OPSIONAL):',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textSecondary,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              TextButton(
                                onPressed: _clearForm,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(44, 36),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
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
                              _templatePill(
                                  'Pinjam Gedung FT 03', 'gedung'),
                              _templatePill(
                                  'Pinjam Sound & Mikrofon', 'sound'),
                              _templatePill(
                                  'Izin Kegiatan Ormawa', 'seminar'),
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
                                hintText:
                                    'Mis. Yth. Dekan Fakultas Teknik di Universitas Tidar',
                              ),
                              const SizedBox(height: 12),

                              _field(
                                _eventNameCtrl,
                                'Nama Program Kerja / Kegiatan *',
                                hintText: 'Mis. Workshop Cloud HIMATIF 2026',
                              ),
                              const SizedBox(height: 12),

                              _field(
                                _docTitleCtrl,
                                'Perihal Surat *',
                                hintText:
                                    'Mis. Permohonan Peminjaman Ruang Kelas FT 03',
                              ),
                              const SizedBox(height: 12),

                              _responsivePair(
                                isWide,
                                _field(
                                  _secretaryNameCtrl,
                                  'Sekretaris Panitia (Penyusun) *',
                                  hintText: 'Nama lengkap sekretaris',
                                ),
                                _field(
                                  _secretaryNimCtrl,
                                  'NPM Sekretaris (10 Digit) *',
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
                                  hintText: 'Nama lengkap ketua pelaksana',
                                ),
                                _field(
                                  _submitterNimCtrl,
                                  'NPM Ketua Pelaksana (10 Digit) *',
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
                                  'Hari & Tanggal Pelaksanaan *',
                                  hintText: 'Mis. Sabtu, 14 November 2026',
                                ),
                                _field(
                                  _eventTimeCtrl,
                                  'Waktu Peminjaman *',
                                  hintText: 'Mis. 08.00 - 15.00 WIB',
                                ),
                              ),
                              const SizedBox(height: 12),

                              _field(
                                _locationCtrl,
                                'Tempat / Ruangan yang Dipinjam *',
                                hintText:
                                    'Mis. Gedung FT 03 Ruang Kelas E.03.3.04',
                              ),
                              const SizedBox(height: 12),

                              _responsivePair(
                                isWide,
                                _field(
                                  _borrowedItemsCtrl,
                                  'Rincian Fasilitas / Ruang *',
                                  hintText:
                                      'Mis. 2 ruang kelas + proyektor + sound',
                                ),
                                _field(
                                  _contactCtrl,
                                  'Contact Person Panitia (WhatsApp) *',
                                  fieldKey: const Key('whatsapp_field'),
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

                              // Attachment area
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
                                      color: _fileAttached
                                          ? AppTheme.sealGreenBorder
                                          : AppTheme.borderStrong,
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
                              const SizedBox(height: 20),

                              Row(
                                children: [
                                  SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      onPressed: () {
                                        if (widget.isTab) {
                                          widget.onSubmitted?.call();
                                        } else if (Navigator.canPop(context)) {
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
                                            (_isSubmitting || !canSubmit)
                                                ? null
                                                : _submit,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.navy900,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8)),
                                        ),
                                        child: Text(
                                          _isSubmitting
                                              ? 'Mengirim ke Server...'
                                              : 'Daftarkan Surat Resmi',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700),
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

  Widget _field(
    TextEditingController ctrl,
    String label, {
    Key? fieldKey,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    String? hintText,
    String? helperText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextFormField(
          key: fieldKey,
          controller: ctrl,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            hintText: hintText,
            helperText: helperText,
            helperStyle: const TextStyle(fontSize: 11),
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
