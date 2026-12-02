import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../models/letter_document.dart';
import '../services/local_store.dart';
import '../utils/phone_utils.dart';
import 'review_screen.dart';

/// Mirrors submit.html exactly: category selector, reg number preview,
/// all form fields, template quick-fill, file attachment area, alur info.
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

  // Form fields
  String _docType = 'Peminjaman Tempat / Gedung';
  final _eventNameCtrl = TextEditingController(
      text: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026');
  final _docTitleCtrl = TextEditingController(
      text: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas');
  final _secretaryNameCtrl =
      TextEditingController(text: 'Hanif Abdillah Alatas');
  final _secretaryNimCtrl = TextEditingController(text: '2420506041');
  final _submitterNameCtrl =
      TextEditingController(text: 'Emannuel Henji Pratama Putra');
  final _submitterNimCtrl = TextEditingController(text: '2505060012');
  final _eventDateCtrl = TextEditingController(
      text: 'Minggu dan Sabtu, 27 September dan 3 Oktober 2026');
  final _eventTimeCtrl = TextEditingController(text: '06.00 - 16.00 WIB');
  final _locationCtrl = TextEditingController(
      text: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06');
  final _borrowedItemsCtrl = TextEditingController(
      text: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06');
  final _contactCtrl = TextEditingController(text: '6285184709553');

  String _regPreview = '';
  bool _fileAttached = true;
  String _attachmentName = 'surat_permohonan_digitalwave_2026.pdf';
  int _attachmentSizeBytes = 1468006;
  bool _isSubmitting = false;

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

  Future<void> _pickPdfFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (file == null) return;
      final sizeBytes = file.lengthSync() ?? await file.length() ?? 0;
      if (sizeBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran berkas PDF melebihi batas maksimal 5 MB.'),
            backgroundColor: Color(0xFFB91C1C),
          ),
        );
        return;
      }
      setState(() {
        _fileAttached = true;
        _attachmentName = file.name;
        _attachmentSizeBytes = sizeBytes;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berkas "${file.name}" berhasil dilampirkan.')),
      );
    } catch (_) {
      setState(() {
        _fileAttached = true;
        _attachmentName = 'surat_permohonan_digitalwave_2026.pdf';
        _attachmentSizeBytes = 1468006;
      });
    }
  }

  final _docTypes = [
    'Peminjaman Tempat / Gedung',
    'Peminjaman Fasilitas / Alat',
    'Permohonan Izin Kegiatan',
  ];

  @override
  void initState() {
    super.initState();
    _updateRegPreview();
  }

  void _updateRegPreview() {
    final rnd = 30 + Random().nextInt(10);
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    setState(() => _regPreview =
        'Nomor Registrasi: 0$rnd.a/E/$code/HIMATIF/UNTIDAR/X/2026');
  }

  void _applyTemplate(String type) {
    setState(() {
      if (type == 'gedung') {
        _docType = 'Peminjaman Tempat / Gedung';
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
        _docTitleCtrl.text =
            'Surat Permohonan Izin Workshop Cloud & DevOps 2026';
        _eventNameCtrl.text = 'HIMATIF DevConnect 2026';
        _locationCtrl.text = 'Auditorium Gedung FT 01 Lantai 3';
        _borrowedItemsCtrl.text =
            'Izin kegiatan, keamanan satpam, dan auditorium FT 01';
        _eventDateCtrl.text = 'Sabtu, 7 November 2026';
        _eventTimeCtrl.text = '08.00 - 15.00 WIB';
      }
      _updateRegPreview();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Template berhasil diterapkan!')),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_fileAttached) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap lampirkan berkas PDF surat resmi terlebih dahulu.'),
          backgroundColor: Color(0xFFB45309),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final normalizedContact =
        PhoneUtils.normalizeWhatsAppNumber(_contactCtrl.text);
    _contactCtrl.text = normalizedContact;

    final rnd = 30 + Random().nextInt(69);
    final code = _docType.contains('Kegiatan') ? 'PH' : 'PM';
    final newId = 'DOC-UNTIDAR-0${rnd}A';
    final newReg = '0$rnd.a/E/$code/HIMATIF/UNTIDAR/X/2026';
    final uuid =
        '9a${Random().nextInt(999999).toRadixString(36)}-4e81-8b29-${Random().nextInt(999999).toRadixString(36)}';

    final localDoc = LetterDocument(
      id: newId,
      regNumber: newReg,
      title: _docTitleCtrl.text.trim(),
      type: _docType,
      eventName: _eventNameCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      eventDate: _eventDateCtrl.text.trim(),
      eventTime: _eventTimeCtrl.text.trim(),
      submitterName: _submitterNameCtrl.text.trim(),
      submitterNim: _submitterNimCtrl.text.trim(),
      secretaryName: _secretaryNameCtrl.text.trim(),
      secretaryNim: _secretaryNimCtrl.text.trim(),
      borrowedItems: _borrowedItemsCtrl.text.trim(),
      contactPerson: normalizedContact,
      status: 'menunggu_pelaksana',
      qrToken: uuid,
      dispositionNote: '',
      attachmentName: _attachmentName,
      attachmentSizeBytes: _attachmentSizeBytes,
      secretaryApproval: ApprovalStage(
        by: _secretaryNameCtrl.text.trim(),
        npmOrNip: _secretaryNimCtrl.text.trim(),
        at: _currentIndonesianDate(),
      ),
    );

    final savedDoc = await widget.store.submitDoc(localDoc, {
      'regNumber': newReg,
      'title': localDoc.title,
      'type': localDoc.type,
      'eventName': localDoc.eventName,
      'location': localDoc.location,
      'eventDate': localDoc.eventDate,
      'eventTime': localDoc.eventTime,
      'submitterName': localDoc.submitterName,
      'contactPerson': localDoc.contactPerson,
      'attachmentName': _attachmentName,
    });

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.store.isApiConnected
            ? 'Surat berhasil didaftarkan ke Server & ValidIn UNTIDAR!'
            : 'Surat berhasil didaftarkan ke penyimpanan lokal ValidIn!'),
      ),
    );

    widget.onSubmitted?.call();

    Future.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewScreen(doc: savedDoc, store: widget.store),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.store.currentRole;
    final isSecretary = role == 'sekretaris';

    final body = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            // Page header
            const Text('Formulir Pengajuan Surat & Perizinan HIMATIF',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy900)),
            const SizedBox(height: 2),
            const Text(
                'Gunakan formulir ini untuk mengajukan permohonan peminjaman gedung/kelas FT 03, alat, atau izin kegiatan resmi ke Dekanat FT UNTIDAR.',
                style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
            const SizedBox(height: 16),

            // Role access notice (non-sekretaris)
            if (!isSecretary)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: const Color(0xFFFDE047), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚠️ Perhatian Hak Akses',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                            fontSize: 13)),
                    const SizedBox(height: 4),
                    const Text(
                        'Penyusunan dan pengunggahan berkas adalah wewenang Sekretaris Panitia (Hanif Abdillah Alatas).',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF92400E),
                            height: 1.4)),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        widget.store.setRole('sekretaris');
                        setState(() {});
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB45309),
                        side: const BorderSide(color: Color(0xFFB45309)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                      ),
                      child: const Text('Beralih ke Akun Sekretaris Panitia →',
                          style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ),

            // Template selector box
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
                  const Text('⚡ TEMPLATE CEPAT PENGAJUAN SURAT:',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textSecondary,
                          letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _templatePill(
                          '🏢 Pinjam Gedung FT 03 Ruang Kelas', 'gedung'),
                      _templatePill('🎤 Pinjam Sound & Mikrofon FT', 'sound'),
                      _templatePill(
                          '📋 Izin Kegiatan Workshop Ormawa', 'seminar'),
                    ],
                  ),
                ],
              ),
            ),

            // Form card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Kategori Surat
                      _label('Kategori Surat Permohonan *'),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.borderStrong),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _docType,
                            isExpanded: true,
                            style: const TextStyle(
                                fontSize: 13, color: AppTheme.textPrimary),
                            items: _docTypes
                                .map((t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t,
                                        style: const TextStyle(fontSize: 12))))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _docType = v);
                                _updateRegPreview();
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Reg number preview badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: Text(_regPreview,
                            style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                                color: Color(0xFF0369A1),
                                fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(height: 14),

                      // Nama Kegiatan
                      _field(_eventNameCtrl, 'Nama Program Kerja / Kegiatan *'),
                      const SizedBox(height: 12),

                      // Perihal Surat
                      _field(_docTitleCtrl, 'Perihal Surat *'),
                      const SizedBox(height: 12),

                      // Sekretaris & NPM
                      Row(children: [
                        Expanded(
                            child: _field(_secretaryNameCtrl,
                                'Sekretaris Panitia (Penyusun Surat) *')),
                        const SizedBox(width: 10),
                        Expanded(
                            child:
                                _field(_secretaryNimCtrl, 'NPM Sekretaris *')),
                      ]),
                      const SizedBox(height: 12),

                      // Ketua Pelaksana & NPM
                      Row(children: [
                        Expanded(
                            child: _field(
                                _submitterNameCtrl, 'Ketua Pelaksana *')),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _field(
                                _submitterNimCtrl, 'NPM Ketua Pelaksana *')),
                      ]),
                      const SizedBox(height: 12),

                      // Tanggal & Waktu
                      Row(children: [
                        Expanded(
                            child: _field(_eventDateCtrl,
                                'Hari & Tanggal Pelaksanaan *')),
                        const SizedBox(width: 10),
                        Expanded(
                            child:
                                _field(_eventTimeCtrl, 'Waktu Peminjaman *')),
                      ]),
                      const SizedBox(height: 12),

                      // Lokasi
                      _field(_locationCtrl, 'Tempat / Ruangan yang Dipinjam *'),
                      const SizedBox(height: 12),

                      // Rincian & CP
                      Row(children: [
                        Expanded(
                            child: _field(_borrowedItemsCtrl,
                                'Rincian Fasilitas / Ruang *')),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _field(
                          _contactCtrl,
                          'Contact Person Panitia (WhatsApp) *',
                          keyboardType: TextInputType.number,
                          inputFormatters: PhoneUtils.whatsAppInputFormatters,
                          validator: PhoneUtils.validateWhatsAppField,
                          hintText: '6285184709553 / 085184709553',
                          helperText: '10–15 digit angka (08 → 628)',
                        )),
                      ]),
                      const SizedBox(height: 14),

                      // Alur pengesahan info box
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: const Color(0xFFBFDBFE), width: 1.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Alur Pengesahan Berjenjang (Tahap 1):',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.untidarBlue,
                                    fontSize: 12)),
                            const SizedBox(height: 4),
                            RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF1E40AF),
                                    height: 1.45),
                                children: [
                                  TextSpan(
                                      text:
                                          'Surat disusun dan diunggah langsung oleh '),
                                  TextSpan(
                                      text:
                                          'Sekretaris Panitia (Hanif Abdillah Alatas)',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800)),
                                  TextSpan(
                                      text:
                                          '. Setelah dikirim, surat otomatis dibubuhi paraf kesekretariatan dan diteruskan ke meja '),
                                  TextSpan(
                                      text:
                                          'Ketua Pelaksana (Emannuel Henji Pratama Putra)',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800)),
                                  TextSpan(text: ' untuk ditandatangani.'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // File upload area (real FilePicker PDF)
                      _label('Lampiran Berkas PDF Surat UNTIDAR (Maks. 5MB) *'),
                      GestureDetector(
                        onTap: _pickPdfFile,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              vertical: 24, horizontal: 16),
                          decoration: BoxDecoration(
                            color: _fileAttached
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _fileAttached
                                  ? AppTheme.sealGreenBorder
                                  : AppTheme.borderLight,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _fileAttached
                                    ? Icons.check_circle
                                    : Icons.cloud_upload_outlined,
                                size: 36,
                                color: _fileAttached
                                    ? AppTheme.sealGreen
                                    : AppTheme.textTertiary,
                              ),
                              const SizedBox(height: 6),
                              const Text('Berkas Surat Siap Diregistrasi',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13)),
                              const SizedBox(height: 2),
                              const Text(
                                  'Format resmi kop surat HIMATIF & Universitas Tidar',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary)),
                              if (_fileAttached) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '$_attachmentName (${_formatBytes(_attachmentSizeBytes)}) • ✓ Terlampir',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2563EB),
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _pickPdfFile,
                                      icon: const Icon(Icons.swap_horiz,
                                          size: 14),
                                      label: const Text('Ganti PDF',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() => _fileAttached = false);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'Berkas lampiran telah dihapus.')),
                                        );
                                      },
                                      icon: const Icon(Icons.delete_outline,
                                          size: 14, color: Color(0xFFDC2626)),
                                      label: const Text('Hapus Berkas',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFFDC2626),
                                              fontWeight: FontWeight.w600)),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                            color: Color(0xFFFCA5A5)),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                const SizedBox(height: 6),
                                const Text(
                                  '⚠️ Belum ada berkas terlampir',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _pickPdfFile,
                                  icon: const Icon(Icons.attach_file, size: 14),
                                  label: const Text(
                                      'Pilih Berkas PDF dari Perangkat',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Submit buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                            ),
                            child: const Text('Batal'),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: _isSubmitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.navy900,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                            child: Text(
                                _isSubmitting
                                    ? 'Menyimpan...'
                                    : 'Simpan & Daftarkan Surat Resmi →',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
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
      ),
      ),
      ),
      );

    if (widget.isTab) {
      return Container(
        color: const Color(0xFFF8FAFC),
        child: body,
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Buat Surat Baru'),
        leading: BackButton(onPressed: () => Navigator.pop(context)),
      ),
      body: body,
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text,
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary)),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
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
          controller: ctrl,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            isDense: true,
            hintText: hintText,
            helperText: helperText,
            helperStyle: const TextStyle(fontSize: 10),
          ),
          style: const TextStyle(fontSize: 12),
          validator: validator ??
              (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
        ),
      ],
    );
  }

  Widget _templatePill(String label, String type) {
    return GestureDetector(
      onTap: () => _applyTemplate(type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderStrong),
        ),
        child: Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary)),
      ),
    );
  }
}
