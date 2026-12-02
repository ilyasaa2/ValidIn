import 'package:flutter/foundation.dart';
import '../core/api_exception.dart';
import '../data/models.dart';
import '../data/validin_repository.dart';
import '../utils/phone_utils.dart';

class SubmitFeedback {
  final SubmitOutcome? outcome;
  final LetterDocument? document;
  final String message;
  final bool isError;

  const SubmitFeedback({
    this.outcome,
    this.document,
    required this.message,
    this.isError = false,
  });
}

class SubmissionController extends ChangeNotifier {
  SubmissionController(this._repo);

  final ValidInRepository _repo;

  bool submitting = false;
  bool syncing = false;
  bool checkingSlots = false;
  List<SubmissionDraft> pending = [];
  List<RoomAvailabilitySlot> busySlots = [];
  Map<String, String> fieldErrors = {};

  int get pendingCount => pending.length;
  int get failedPendingCount =>
      pending.where((d) => d.lastError != null && d.lastError!.isNotEmpty).length;

  void clearFieldError(String field) {
    if (fieldErrors.containsKey(field)) {
      fieldErrors = Map<String, String>.from(fieldErrors)..remove(field);
      notifyListeners();
    }
  }

  void clearAllErrors() {
    if (fieldErrors.isNotEmpty) {
      fieldErrors = {};
      notifyListeners();
    }
  }

  Future<void> loadPending() async {
    pending = await _repo.pending();
    notifyListeners();
  }

  Future<void> checkAvailability({
    required String location,
    String? eventDate,
  }) async {
    if (location.trim().length < 3) {
      if (busySlots.isNotEmpty) {
        busySlots = [];
        notifyListeners();
      }
      return;
    }
    checkingSlots = true;
    notifyListeners();
    try {
      busySlots = await _repo.checkAvailability(
        location: location,
        eventDate: eventDate,
      );
    } on ApiException {
      busySlots = [];
    } finally {
      checkingSlots = false;
      notifyListeners();
    }
  }

  Map<String, String> _validateLocal(SubmissionDraft d) {
    final errs = <String, String>{};
    if (d.title.trim().length < 5) {
      errs['title'] = 'Perihal / judul surat minimal 5 karakter.';
    }
    if (d.eventName.trim().length < 3) {
      errs['eventName'] = 'Nama kegiatan wajib diisi.';
    }
    if (d.location.trim().length < 3) {
      errs['location'] = 'Tempat atau ruangan wajib diisi.';
    }
    if (d.borrowedItems.trim().length < 3) {
      errs['borrowedItems'] = 'Rincian fasilitas atau keperluan wajib diisi.';
    }
    if (d.eventDate.trim().isEmpty) {
      errs['eventDate'] = 'Hari dan tanggal wajib diisi.';
    }
    if (d.eventTime.trim().isEmpty) {
      errs['eventTime'] = 'Waktu kegiatan wajib diisi.';
    }
    if (d.submitterName.trim().isEmpty) {
      errs['submitterName'] = 'Nama Ketua Pelaksana wajib diisi.';
    }
    if (!RegExp(r'^[0-9]{10}$').hasMatch(d.submitterNim.trim())) {
      errs['submitterNim'] = 'NPM Ketua Pelaksana wajib 10 digit angka.';
    }
    if (d.secretaryName.trim().isEmpty) {
      errs['secretaryName'] = 'Nama Sekretaris wajib diisi.';
    }
    if (!RegExp(r'^[0-9]{10}$').hasMatch(d.secretaryNim.trim())) {
      errs['secretaryNim'] = 'NPM Sekretaris wajib 10 digit angka.';
    }
    if (!PhoneUtils.isValidWhatsApp(d.contactPerson)) {
      errs['contactPerson'] =
          'Nomor WhatsApp harus 10–15 digit angka (standar E.164).';
    }
    if (d.attachmentName.trim().isEmpty) {
      errs['attachment'] = 'Lampiran berkas PDF surat wajib dipilih.';
    }
    return errs;
  }

  Future<SubmitFeedback?> submit(
    SubmissionDraft draft, {
    bool skipLocalValidation = false,
  }) async {
    if (submitting) return null;

    fieldErrors = skipLocalValidation ? {} : _validateLocal(draft);
    if (fieldErrors.isNotEmpty) {
      notifyListeners();
      return const SubmitFeedback(
        message: 'Periksa kembali kolom isian yang bertanda merah.',
        isError: true,
      );
    }

    submitting = true;
    notifyListeners();
    try {
      final res = await _repo.submitDocument(draft);
      pending = await _repo.pending();
      final msg = switch (res.outcome) {
        SubmitOutcome.created => 'Pengajuan surat berhasil dibuat di server.',
        SubmitOutcome.alreadyRecorded =>
          'Pengajuan surat sudah tercatat sebelumnya (idempoten).',
        SubmitOutcome.queued =>
          'Sedang offline: pengajuan disimpan di antrean perangkat dan akan disinkronkan saat terhubung.',
      };
      return SubmitFeedback(
        outcome: res.outcome,
        document: res.document,
        message: msg,
        isError: false,
      );
    } on ValidationException catch (e) {
      fieldErrors = e.errors.map(
        (k, v) => MapEntry(k, v.isNotEmpty ? v.first : e.message),
      );
      return SubmitFeedback(message: e.message, isError: true);
    } on ApiException catch (e) {
      return SubmitFeedback(message: e.message, isError: true);
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<SyncReport?> syncPending() async {
    if (syncing) return null;
    syncing = true;
    notifyListeners();
    try {
      final report = await _repo.syncPending();
      pending = await _repo.pending();
      return report;
    } on UnauthorizedException {
      pending = await _repo.pending();
      return null;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> discardDraft(String clientRef) async {
    await _repo.discardPending(clientRef);
    pending = await _repo.pending();
    notifyListeners();
  }

  Future<SubmissionDraft?> takeDraftForEdit(String clientRef) async {
    final draft = await _repo.takePendingForEdit(clientRef);
    pending = await _repo.pending();
    notifyListeners();
    return draft;
  }
}
