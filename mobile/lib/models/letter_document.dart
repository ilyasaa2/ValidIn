class ApprovalStage {
  final String by;
  final String npmOrNip;
  final String at;

  ApprovalStage({required this.by, required this.npmOrNip, required this.at});

  factory ApprovalStage.fromJson(Map<String, dynamic> json) {
    return ApprovalStage(
      by: json['by'] ?? '',
      npmOrNip: json['npmOrNip'] ?? json['npm'] ?? json['nip'] ?? '',
      at: json['at'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'by': by,
        'npmOrNip': npmOrNip,
        'at': at,
      };
}

class LetterDocument {
  final String id;
  final String? clientRef;
  final String regNumber;
  final String title;
  final String type;
  final String eventName;
  final String location;
  final String eventDate;
  final String eventTime;
  final String submitterName;
  final String submitterNim;
  final String secretaryName;
  final String secretaryNim;
  final String ketuaNim;
  final String borrowedItems;
  final String destination;
  final String contactPerson;
  final String contactName;
  final String participantName;
  final String participantNim;
  final bool requiresKetua;
  final bool requiresPembina;
  final String
      status; // 'menunggu_sekretaris', 'menunggu_pelaksana', 'menunggu_ketua', 'menunggu_pembina', 'disetujui', 'revisi'
  final String qrToken;
  final String dispositionNote;
  final String revisionNotes;
  final String attachmentName;
  final int? attachmentSizeBytes;
  final bool hasAttachmentFile;
  final String createdAt;
  final ApprovalStage? secretaryApproval;
  final ApprovalStage? pelaksanaApproval;
  final ApprovalStage? ketuaApproval;
  final ApprovalStage? pembinaApproval;

  LetterDocument({
    required this.id,
    this.clientRef,
    required this.regNumber,
    required this.title,
    required this.type,
    required this.eventName,
    required this.location,
    required this.eventDate,
    required this.eventTime,
    required this.submitterName,
    this.submitterNim = '',
    this.secretaryName = '',
    this.secretaryNim = '',
    this.ketuaNim = '',
    this.borrowedItems = '',
    this.destination = 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    required this.contactPerson,
    this.contactName = '',
    this.participantName = '',
    this.participantNim = '',
    this.requiresKetua = true,
    this.requiresPembina = true,
    required this.status,
    required this.qrToken,
    required this.dispositionNote,
    this.revisionNotes = '',
    this.attachmentName = '',
    this.attachmentSizeBytes,
    this.hasAttachmentFile = false,
    this.createdAt = '',
    this.secretaryApproval,
    this.pelaksanaApproval,
    this.ketuaApproval,
    this.pembinaApproval,
  });

  bool get isApproved => status == 'disetujui';
  bool get isRevision => status == 'revisi' || status == 'perlu_revisi';

  LetterDocument copyWith({
    String? id,
    String? clientRef,
    String? regNumber,
    String? title,
    String? type,
    String? eventName,
    String? location,
    String? eventDate,
    String? eventTime,
    String? submitterName,
    String? submitterNim,
    String? secretaryName,
    String? secretaryNim,
    String? ketuaNim,
    String? borrowedItems,
    String? destination,
    String? contactPerson,
    String? contactName,
    String? participantName,
    String? participantNim,
    bool? requiresKetua,
    bool? requiresPembina,
    String? status,
    String? qrToken,
    String? dispositionNote,
    String? revisionNotes,
    String? attachmentName,
    int? attachmentSizeBytes,
    bool? hasAttachmentFile,
    String? createdAt,
    ApprovalStage? secretaryApproval,
    bool clearSecretaryApproval = false,
    ApprovalStage? pelaksanaApproval,
    bool clearPelaksanaApproval = false,
    ApprovalStage? ketuaApproval,
    bool clearKetuaApproval = false,
    ApprovalStage? pembinaApproval,
    bool clearPembinaApproval = false,
  }) {
    return LetterDocument(
      id: id ?? this.id,
      clientRef: clientRef ?? this.clientRef,
      regNumber: regNumber ?? this.regNumber,
      title: title ?? this.title,
      type: type ?? this.type,
      eventName: eventName ?? this.eventName,
      location: location ?? this.location,
      eventDate: eventDate ?? this.eventDate,
      eventTime: eventTime ?? this.eventTime,
      submitterName: submitterName ?? this.submitterName,
      submitterNim: submitterNim ?? this.submitterNim,
      secretaryName: secretaryName ?? this.secretaryName,
      secretaryNim: secretaryNim ?? this.secretaryNim,
      ketuaNim: ketuaNim ?? this.ketuaNim,
      borrowedItems: borrowedItems ?? this.borrowedItems,
      destination: destination ?? this.destination,
      contactPerson: contactPerson ?? this.contactPerson,
      contactName: contactName ?? this.contactName,
      participantName: participantName ?? this.participantName,
      participantNim: participantNim ?? this.participantNim,
      requiresKetua: requiresKetua ?? this.requiresKetua,
      requiresPembina: requiresPembina ?? this.requiresPembina,
      status: status ?? this.status,
      qrToken: qrToken ?? this.qrToken,
      dispositionNote: dispositionNote ?? this.dispositionNote,
      revisionNotes: revisionNotes ?? this.revisionNotes,
      attachmentName: attachmentName ?? this.attachmentName,
      attachmentSizeBytes: attachmentSizeBytes ?? this.attachmentSizeBytes,
      hasAttachmentFile: hasAttachmentFile ?? this.hasAttachmentFile,
      createdAt: createdAt ?? this.createdAt,
      secretaryApproval: clearSecretaryApproval
          ? null
          : (secretaryApproval ?? this.secretaryApproval),
      pelaksanaApproval: clearPelaksanaApproval
          ? null
          : (pelaksanaApproval ?? this.pelaksanaApproval),
      ketuaApproval:
          clearKetuaApproval ? null : (ketuaApproval ?? this.ketuaApproval),
      pembinaApproval: clearPembinaApproval
          ? null
          : (pembinaApproval ?? this.pembinaApproval),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (clientRef != null) 'clientRef': clientRef,
        'regNumber': regNumber,
        'title': title,
        'type': type,
        'eventName': eventName,
        'location': location,
        'eventDate': eventDate,
        'eventTime': eventTime,
        'submitterName': submitterName,
        'submitterNim': submitterNim,
        'secretaryName': secretaryName,
        'secretaryNim': secretaryNim,
        'ketuaNim': ketuaNim,
        'borrowedItems': borrowedItems,
        'destination': destination,
        'contactPerson': contactPerson,
        'contactName': contactName,
        'participantName': participantName,
        'participantNim': participantNim,
        'requiresKetua': requiresKetua,
        'requiresPembina': requiresPembina,
        'status': status,
        'qrToken': qrToken,
        'dispositionNote': dispositionNote,
        'revisionNotes': revisionNotes,
        'attachmentName': attachmentName,
        'attachmentSizeBytes': attachmentSizeBytes,
        'hasAttachmentFile': hasAttachmentFile,
        'createdAt': createdAt,
        'secretaryApproval': secretaryApproval?.toJson(),
        'pelaksanaApproval': pelaksanaApproval?.toJson(),
        'ketuaApproval': ketuaApproval?.toJson(),
        'pembinaApproval': pembinaApproval?.toJson(),
      };

  factory LetterDocument.fromJson(Map<String, dynamic> json) {
    return LetterDocument(
      id: json['id'] ?? '',
      clientRef: (json['clientRef'] ?? json['client_ref'])?.toString(),
      regNumber: json['regNumber'] ?? '',
      title: json['title'] ?? '',
      type: json['type'] ?? '',
      eventName: json['eventName'] ?? '',
      location: json['location'] ?? '',
      eventDate: json['eventDate'] ?? '',
      eventTime: json['eventTime'] ?? '',
      submitterName: json['submitterName'] ?? '',
      submitterNim: json['submitterNim'] ?? '',
      secretaryName: json['secretaryName'] ?? '',
      secretaryNim: json['secretaryNim'] ?? '',
      ketuaNim: json['ketuaNim'] ?? '',
      borrowedItems: json['borrowedItems'] ?? '',
      destination: json['destination'] ??
          'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      contactPerson: json['contactPerson'] ?? '',
      contactName: json['contactName'] ?? '',
      participantName: json['participantName'] ?? '',
      participantNim: json['participantNim'] ?? '',
      requiresKetua: json['requiresKetua'] != false,
      requiresPembina: json['requiresPembina'] != false,
      status: json['status'] ?? 'menunggu_pelaksana',
      qrToken: json['qrToken'] ?? '',
      dispositionNote: json['dispositionNote'] ?? '',
      revisionNotes: json['revisionNotes'] ?? '',
      attachmentName: json['attachmentName'] ?? '',
      attachmentSizeBytes: json['attachmentSizeBytes'] as int?,
      hasAttachmentFile: json['hasAttachmentFile'] == true,
      createdAt: json['createdAt'] ?? '',
      secretaryApproval: json['secretaryApproval'] != null
          ? ApprovalStage.fromJson(
              Map<String, dynamic>.from(json['secretaryApproval']))
          : null,
      pelaksanaApproval: json['pelaksanaApproval'] != null
          ? ApprovalStage.fromJson(
              Map<String, dynamic>.from(json['pelaksanaApproval']))
          : null,
      ketuaApproval: json['ketuaApproval'] != null
          ? ApprovalStage.fromJson(
              Map<String, dynamic>.from(json['ketuaApproval']))
          : null,
      pembinaApproval: json['pembinaApproval'] != null
          ? ApprovalStage.fromJson(
              Map<String, dynamic>.from(json['pembinaApproval']))
          : null,
    );
  }
}
