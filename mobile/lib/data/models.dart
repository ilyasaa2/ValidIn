import 'dart:math';
import '../models/letter_document.dart';

export '../models/letter_document.dart';

String uuidV4() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).toList();
  return '${h[0]}${h[1]}${h[2]}${h[3]}-'
      '${h[4]}${h[5]}-'
      '${h[6]}${h[7]}-'
      '${h[8]}${h[9]}-'
      '${h[10]}${h[11]}${h[12]}${h[13]}${h[14]}${h[15]}';
}

class Fetched<T> {
  final T data;
  final bool fromCache;
  final DateTime? savedAt;

  const Fetched(
    this.data, {
    this.fromCache = false,
    this.savedAt,
  });
}

enum SubmitOutcome {
  created,
  alreadyRecorded,
  queued,
}

class SyncReport {
  int sent = 0;
  int failed = 0;
  int remaining = 0;
  bool offline = false;

  @override
  String toString() =>
      'SyncReport(sent: $sent, failed: $failed, remaining: $remaining, offline: $offline)';
}

class SubmissionResult {
  final SubmitOutcome outcome;
  final LetterDocument document;

  const SubmissionResult({
    required this.outcome,
    required this.document,
  });
}

class RoomAvailabilitySlot {
  final String id;
  final String regNumber;
  final String title;
  final String location;
  final String eventDate;
  final String eventTime;
  final String status;

  const RoomAvailabilitySlot({
    required this.id,
    required this.regNumber,
    required this.title,
    required this.location,
    required this.eventDate,
    required this.eventTime,
    required this.status,
  });

  factory RoomAvailabilitySlot.fromJson(Map<String, dynamic> json) {
    return RoomAvailabilitySlot(
      id: json['id']?.toString() ?? '',
      regNumber: json['regNumber']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      eventDate: json['eventDate']?.toString() ?? '',
      eventTime: json['eventTime']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }
}

class SubmissionDraft {
  SubmissionDraft({
    String? clientRef,
    required this.regNumber,
    required this.title,
    required this.type,
    required this.eventName,
    this.destination = 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    required this.location,
    required this.borrowedItems,
    required this.eventDate,
    required this.eventTime,
    required this.submitterName,
    this.submitterNim = '',
    required this.secretaryName,
    this.secretaryNim = '',
    required this.contactPerson,
    this.requiresKetua = false,
    this.requiresPembina = false,
    this.attachmentName = 'surat_permohonan_untidar.pdf',
    this.attachmentSizeBytes,
    this.attachmentBase64,
    String? createdAt,
    this.lastError,
  })  : clientRef = (clientRef != null && clientRef.isNotEmpty)
            ? clientRef
            : uuidV4(),
        createdAt = createdAt ?? _defaultIndonesianDate();

  final String clientRef;
  final String regNumber;
  final String title;
  final String type;
  final String eventName;
  final String destination;
  final String location;
  final String borrowedItems;
  final String eventDate;
  final String eventTime;
  final String submitterName;
  final String submitterNim;
  final String secretaryName;
  final String secretaryNim;
  final String contactPerson;
  final bool requiresKetua;
  final bool requiresPembina;
  final String attachmentName;
  final int? attachmentSizeBytes;
  final String? attachmentBase64;
  final String createdAt;
  String? lastError;

  static String _defaultIndonesianDate() {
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
      'Desember',
    ];
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  Map<String, dynamic> toApi() => {
        'client_ref': clientRef,
        'clientRef': clientRef,
        'regNumber': regNumber,
        'title': title,
        'type': type,
        'eventName': eventName,
        'destination': destination,
        'location': location,
        'borrowedItems': borrowedItems,
        'eventDate': eventDate,
        'eventTime': eventTime,
        'submitterName': submitterName,
        'submitterNim': submitterNim,
        'secretaryName': secretaryName,
        'secretaryNim': secretaryNim,
        'contactPerson': contactPerson,
        'requiresKetua': requiresKetua,
        'requiresPembina': requiresPembina,
        'attachmentName': attachmentName,
        'letterDate': createdAt,
        if (attachmentSizeBytes != null)
          'attachmentSizeBytes': attachmentSizeBytes,
        if (attachmentBase64 != null) 'attachmentBase64': attachmentBase64,
      };

  Map<String, dynamic> toJson() => {
        ...toApi(),
        'createdAt': createdAt,
        if (lastError != null) 'lastError': lastError,
      };

  factory SubmissionDraft.fromJson(Map<String, dynamic> json) {
    return SubmissionDraft(
      clientRef: (json['client_ref'] ?? json['clientRef'])?.toString(),
      regNumber: json['regNumber']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Peminjaman Tempat / Gedung',
      eventName: json['eventName']?.toString() ?? '',
      destination: json['destination']?.toString() ??
          'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      location: json['location']?.toString() ?? '',
      borrowedItems: json['borrowedItems']?.toString() ?? '',
      eventDate: json['eventDate']?.toString() ?? '',
      eventTime: json['eventTime']?.toString() ?? '',
      submitterName: json['submitterName']?.toString() ?? '',
      submitterNim: json['submitterNim']?.toString() ?? '',
      secretaryName: json['secretaryName']?.toString() ?? '',
      secretaryNim: json['secretaryNim']?.toString() ?? '',
      contactPerson: json['contactPerson']?.toString() ?? '',
      requiresKetua: json['requiresKetua'] == true,
      requiresPembina: json['requiresPembina'] == true,
      attachmentName:
          json['attachmentName']?.toString() ?? 'surat_permohonan_untidar.pdf',
      attachmentSizeBytes: json['attachmentSizeBytes'] is num
          ? (json['attachmentSizeBytes'] as num).toInt()
          : null,
      attachmentBase64: json['attachmentBase64']?.toString(),
      createdAt: json['createdAt']?.toString(),
      lastError: json['lastError']?.toString(),
    );
  }

  LetterDocument toPreviewDocument() {
    return LetterDocument(
      id: 'OFFLINE-${clientRef.substring(0, 8).toUpperCase()}',
      clientRef: clientRef,
      regNumber: regNumber,
      title: title,
      type: type,
      eventName: eventName,
      destination: destination,
      location: location,
      borrowedItems: borrowedItems,
      eventDate: eventDate,
      eventTime: eventTime,
      submitterName: submitterName,
      submitterNim: submitterNim,
      secretaryName: secretaryName,
      secretaryNim: secretaryNim,
      contactPerson: contactPerson,
      requiresKetua: requiresKetua,
      requiresPembina: requiresPembina,
      status: 'menunggu_pelaksana',
      createdAt: createdAt,
      qrToken: '',
      dispositionNote: '',
      attachmentName: attachmentName,
      attachmentSizeBytes: attachmentSizeBytes,
      hasAttachmentFile: attachmentBase64 != null,
      secretaryApproval: ApprovalStage(
        by: secretaryName,
        npmOrNip: secretaryNim,
        at: createdAt,
      ),
    );
  }
}

class SecurityScanLog {
  final String docId;
  final String title;
  final String room;
  final DateTime scannedAt;
  final bool isApproved;
  final String officerName;
  final String actionTaken;

  SecurityScanLog({
    required this.docId,
    required this.title,
    required this.room,
    required this.scannedAt,
    required this.isApproved,
    required this.officerName,
    required this.actionTaken,
  });

  Map<String, dynamic> toJson() => {
        'docId': docId,
        'title': title,
        'room': room,
        'scannedAt': scannedAt.toIso8601String(),
        'isApproved': isApproved,
        'officerName': officerName,
        'actionTaken': actionTaken,
      };

  factory SecurityScanLog.fromJson(Map<String, dynamic> json) {
    return SecurityScanLog(
      docId: json['docId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      room: json['room']?.toString() ?? '',
      scannedAt: DateTime.tryParse(json['scannedAt']?.toString() ?? '') ??
          DateTime.now(),
      isApproved: json['isApproved'] == true,
      officerName: json['officerName']?.toString() ?? '',
      actionTaken: json['actionTaken']?.toString() ?? '',
    );
  }
}

class UserProfile {
  final String role;
  final String name;
  final String idNum;
  final String roleLabel;
  final String dept;
  final String dutyDesc;
  final String email;

  const UserProfile({
    this.role = 'sekretaris',
    required this.name,
    required this.idNum,
    required this.roleLabel,
    required this.dept,
    required this.dutyDesc,
    this.email = '',
  });

  static String labelForRole(String role) {
    switch (role) {
      case 'ketua_pelaksana':
        return 'Ketua Pelaksana';
      case 'ketua_himatif':
        return 'Ketua HIMATIF';
      case 'wadek':
        return 'Wakil Dekan I FT';
      case 'satpam':
        return 'Petugas Satpam';
      case 'admin':
        return 'Administrator FT';
      case 'publik':
        return 'Verifikasi QR';
      default:
        return 'Sekretaris Panitia';
    }
  }

  factory UserProfile.fromApiJson(Map<String, dynamic> json) {
    final role = json['role']?.toString() ?? 'sekretaris';
    return UserProfile(
      role: role,
      name: json['name']?.toString() ?? '',
      idNum: json['idNum']?.toString() ?? '',
      roleLabel: json['roleLabel']?.toString() ?? labelForRole(role),
      dept: json['dept']?.toString() ?? 'Fakultas Teknik UNTIDAR',
      dutyDesc: json['dutyDesc']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role,
        'name': name,
        'idNum': idNum,
        'roleLabel': roleLabel,
        'dept': dept,
        'dutyDesc': dutyDesc,
        'email': email,
      };
}
