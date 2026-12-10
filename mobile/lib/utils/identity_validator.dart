import '../data/models.dart';

class AuthorityOfficial {
  const AuthorityOfficial({
    required this.role,
    required this.name,
    required this.idNum,
  });

  final String role;
  final String name;
  final String idNum;
}

class SignerIdentityCheckResult {
  const SignerIdentityCheckResult({
    required this.ok,
    this.docName = '-',
    this.docId = '-',
    this.userName = '-',
    this.userId = '-',
    this.message = '',
  });

  final bool ok;
  final String docName;
  final String docId;
  final String userName;
  final String userId;
  final String message;
}

class SubmissionIdentityValidationResult {
  const SubmissionIdentityValidationResult({
    required this.ok,
    this.message = '',
    this.canonicalSecretary,
    this.canonicalSubmitter,
  });

  final bool ok;
  final String message;
  final AuthorityOfficial? canonicalSecretary;
  final AuthorityOfficial? canonicalSubmitter;
}

class IdentityValidator {
  IdentityValidator._();

  static const Map<String, String> roleLabels = {
    'sekretaris': 'Sekretaris Panitia',
    'ketua_pelaksana': 'Ketua Pelaksana',
    'ketua_himatif': 'Ketua HIMATIF',
    'wadek': 'Wakil Dekan FT',
  };

  static String roleLabel(String role) => roleLabels[role] ?? role;

  static String normalizeName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  static String stripAcademicTitles(String name) {
    return name
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(prof|dr|ir|h|hj|drs|dra|s\.?\s*t|m\.?\s*t|s\.?\s*kom|m\.?\s*kom|s\.?\s*si|m\.?\s*si|m\.?\s*sc|ph\.?\s*d|s\.?\s*pd|m\.?\s*pd|m\.?\s*eng)\b\.?',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[.,]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String normalizeIdNumber(String id) {
    return id.replaceAll(RegExp(r'[\s.\-,]+'), '').trim().toUpperCase();
  }

  static ({bool ok, String idNum, String message}) validateOfficialIdFormat({
    required String role,
    required String rawId,
  }) {
    final clean = rawId.trim();
    final label = roleLabel(role);
    if (clean.isEmpty) {
      return (ok: false, idNum: '', message: 'Nomor Induk ($label) wajib diisi.');
    }
    final compact = clean.replaceAll(RegExp(r'[\s.\-]'), '');
    if (RegExp(r'[A-Za-z]').hasMatch(compact) ||
        !RegExp(r'^\d+$').hasMatch(compact)) {
      return (
        ok: false,
        idNum: '',
        message:
            'Format Nomor Induk ($label) tidak valid: NIP/NPM tidak boleh mengandung huruf atau simbol non-angka ("$clean").',
      );
    }
    if (role == 'wadek') {
      if (!RegExp(r'^\d{18}$').hasMatch(compact)) {
        return (
          ok: false,
          idNum: '',
          message:
              'Format NIP $label tidak valid ("$clean"): NIP ASN wajib tepat 18 digit angka.',
        );
      }
      return (ok: true, idNum: compact, message: '');
    }
    if (role == 'sekretaris' ||
        role == 'ketua_pelaksana' ||
        role == 'ketua_himatif') {
      if (!RegExp(r'^\d{10}$').hasMatch(compact)) {
        return (
          ok: false,
          idNum: '',
          message:
              'Format NPM $label tidak valid ("$clean"): NPM mahasiswa UNTIDAR wajib tepat 10 digit angka.',
        );
      }
      return (ok: true, idNum: compact, message: '');
    }
    return (ok: true, idNum: compact, message: '');
  }

  static final List<AuthorityOfficial> _defaultOfficials = [
    const AuthorityOfficial(
      role: 'sekretaris',
      name: 'Hanif Abdillah Alatas',
      idNum: '2420506041',
    ),
    const AuthorityOfficial(
      role: 'ketua_pelaksana',
      name: 'Emannuel Henji Pratama Putra',
      idNum: '2505060012',
    ),
    const AuthorityOfficial(
      role: 'ketua_himatif',
      name: 'Naufal Miftakhul Siddiq',
      idNum: '2440506060',
    ),
    const AuthorityOfficial(
      role: 'wadek',
      name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
      idNum: '197510302021211005',
    ),
  ];

  static final List<AuthorityOfficial> _syncedOfficials = [];

  static void registerSyncedOfficials(List<AuthorityOfficial> officials) {
    _syncedOfficials
      ..clear()
      ..addAll(officials);
  }

  static List<AuthorityOfficial> allOfficials() {
    final map = <String, AuthorityOfficial>{};
    for (final o in _defaultOfficials) {
      map['${o.role}:${normalizeIdNumber(o.idNum)}'] = o;
    }
    for (final o in _syncedOfficials) {
      map['${o.role}:${normalizeIdNumber(o.idNum)}'] = o;
    }
    return map.values.toList();
  }

  static List<AuthorityOfficial> officialsForRole(String role) {
    return allOfficials().where((o) => o.role == role).toList();
  }

  static AuthorityOfficial? findOfficialInAnyRole({
    required String name,
    required String idNum,
  }) {
    final officials = allOfficials();
    final targetId = normalizeIdNumber(idNum);
    final targetName = normalizeName(name);
    final targetCore = stripAcademicTitles(name);

    if (targetId.isNotEmpty) {
      for (final o in officials) {
        if (normalizeIdNumber(o.idNum) == targetId) return o;
      }
    }
    if (targetName.isNotEmpty) {
      for (final o in officials) {
        if (normalizeName(o.name) == targetName) return o;
      }
    }
    if (targetCore.length >= 6) {
      for (final o in officials) {
        if (stripAcademicTitles(o.name) == targetCore) return o;
      }
    }
    return null;
  }

  static ({bool ok, AuthorityOfficial? official, String message})
      validateOfficialRoleBinding({
    required String expectedRole,
    required String name,
    required String idNum,
  }) {
    final cleanName = name.trim();
    final cleanId = idNum.trim();
    final targetName = normalizeName(cleanName);
    final targetId = normalizeIdNumber(cleanId);
    final targetCore = stripAcademicTitles(cleanName);
    final label = roleLabel(expectedRole);
    final roleOfficials = officialsForRole(expectedRole);

    // 1. Cek tertukarnya kolom jabatan antar pejabat (Role-to-Person Binding)
    final crossMatch = findOfficialInAnyRole(name: cleanName, idNum: cleanId);
    if (crossMatch != null && crossMatch.role != expectedRole) {
      final exactInRole = roleOfficials.any(
        (u) =>
            normalizeName(u.name) == targetName &&
            normalizeIdNumber(u.idNum) == targetId,
      );
      if (!exactInRole) {
        return (
          ok: false,
          official: null,
          message:
              'Ketidaksesuaian Jabatan: ${crossMatch.name} terdaftar sebagai ${roleLabel(crossMatch.role)}, bukan $label.',
        );
      }
    }

    // 2. Validasi panjang & karakter digit NPM (10) / NIP ASN (18)
    final idCheck =
        validateOfficialIdFormat(role: expectedRole, rawId: cleanId);
    if (!idCheck.ok) {
      return (ok: false, official: null, message: idCheck.message);
    }

    // 3. Validasi ketat gelar akademik pejabat fakultas (wadek)
    if (expectedRole == 'wadek' && roleOfficials.isNotEmpty) {
      final canonicalWadek = roleOfficials.firstWhere(
        (u) =>
            normalizeIdNumber(u.idNum) == idCheck.idNum ||
            stripAcademicTitles(u.name) == targetCore,
        orElse: () => roleOfficials.first,
      );
      if (normalizeIdNumber(canonicalWadek.idNum) == idCheck.idNum) {
        if (normalizeName(canonicalWadek.name) != targetName) {
          return (
            ok: false,
            official: null,
            message:
                'Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${canonicalWadek.name}"), bukan "${cleanName.isEmpty ? '-' : cleanName}".',
          );
        }
        return (ok: true, official: canonicalWadek, message: '');
      }
    }

    // 4. Pencocokan eksak pejabat terdaftar pada jabatan tersebut
    for (final official in roleOfficials) {
      if (normalizeName(official.name) == targetName &&
          normalizeIdNumber(official.idNum) == idCheck.idNum) {
        return (ok: true, official: official, message: '');
      }
    }

    return (
      ok: false,
      official: null,
      message:
          'Identitas $label ("${cleanName.isEmpty ? '-' : cleanName} · ${cleanId.isEmpty ? '-' : cleanId}") tidak cocok dengan pejabat resmi terdaftar pada jabatan $label.',
    );
  }

  static AuthorityOfficial? findRegisteredOfficial({
    required String role,
    required String name,
    required String idNum,
  }) {
    final res = validateOfficialRoleBinding(
      expectedRole: role,
      name: name,
      idNum: idNum,
    );
    return res.ok ? res.official : null;
  }

  static ({String name, String idNum}) expectedSignerForRole(
    LetterDocument doc,
    String role,
  ) {
    switch (role) {
      case 'sekretaris':
        return (
          name: doc.secretaryName.trim(),
          idNum: doc.secretaryNim.trim(),
        );
      case 'ketua_pelaksana':
        return (
          name: doc.submitterName.trim(),
          idNum: doc.submitterNim.trim(),
        );
      case 'ketua_himatif':
        return (
          name: doc.ketuaName.trim().isNotEmpty
              ? doc.ketuaName.trim()
              : 'Naufal Miftakhul Siddiq',
          idNum: doc.ketuaNim.trim().isNotEmpty
              ? doc.ketuaNim.trim()
              : '2440506060',
        );
      case 'wadek':
        return (
          name: doc.pembinaName.trim().isNotEmpty
              ? doc.pembinaName.trim()
              : 'Dr. Sigit Iswahyudi, S.T., M.T.',
          idNum: doc.pembinaNip.trim().isNotEmpty
              ? doc.pembinaNip.trim()
              : '197510302021211005',
        );
      default:
        return (name: '', idNum: '');
    }
  }

  static ({
    bool hasApproval,
    bool verified,
    String name,
    String idNum,
    String? at,
    String? reason,
  }) resolveVerifiedApprovalStamp({
    required LetterDocument doc,
    required String role,
  }) {
    ApprovalStage? stage;
    if (role == 'sekretaris') {
      stage = doc.secretaryApproval;
    } else if (role == 'ketua_pelaksana') {
      stage = doc.pelaksanaApproval;
    } else if (role == 'ketua_himatif') {
      stage = doc.ketuaApproval;
    } else if (role == 'wadek') {
      stage = doc.pembinaApproval;
    }

    if (stage == null) {
      return (
        hasApproval: false,
        verified: false,
        name: '',
        idNum: '',
        at: null,
        reason: null,
      );
    }

    final signedName = stage.by.trim();
    final signedId = stage.npmOrNip.trim();
    final bind = validateOfficialRoleBinding(
      expectedRole: role,
      name: signedName,
      idNum: signedId,
    );
    if (!bind.ok || bind.official == null) {
      return (
        hasApproval: true,
        verified: false,
        name: '',
        idNum: '',
        at: stage.at,
        reason: bind.message,
      );
    }

    final expected = expectedSignerForRole(doc, role);
    if (expected.name.isNotEmpty &&
        expected.idNum.isNotEmpty &&
        (normalizeName(expected.name) != normalizeName(bind.official!.name) ||
            normalizeIdNumber(expected.idNum) !=
                normalizeIdNumber(bind.official!.idNum))) {
      return (
        hasApproval: true,
        verified: false,
        name: '',
        idNum: '',
        at: stage.at,
        reason:
            'Stempel ditahan: Penanda tangan (${signedName.isEmpty ? '-' : signedName}) tidak cocok dengan kolom pejabat surat (${expected.name}).',
      );
    }

    return (
      hasApproval: true,
      verified: true,
      name: bind.official!.name,
      idNum: bind.official!.idNum,
      at: stage.at,
      reason: null,
    );
  }

  static SignerIdentityCheckResult checkExactSignerIdentity({
    required LetterDocument doc,
    required UserProfile user,
    String? roleOverride,
  }) {
    final role = roleOverride ?? user.role;
    final expected = expectedSignerForRole(doc, role);
    final activeName = user.name.trim();
    final activeId = user.idNum.trim();

    final activeFmt = validateOfficialIdFormat(role: role, rawId: activeId);
    if (!activeFmt.ok) {
      return SignerIdentityCheckResult(
        ok: false,
        docName: expected.name.isEmpty ? '-' : expected.name,
        docId: expected.idNum.isEmpty ? '-' : expected.idNum,
        userName: activeName.isEmpty ? '-' : activeName,
        userId: activeId.isEmpty ? '-' : activeId,
        message: 'Gagal Menandatangani: ${activeFmt.message}',
      );
    }

    final officials = allOfficials();
    AuthorityOfficial? crossMatchFor(String n, String id) {
      final tId = normalizeIdNumber(id);
      final tName = normalizeName(n);
      final tCore = stripAcademicTitles(n);
      for (final o in officials) {
        if (o.role == role) continue;
        if ((tId.isNotEmpty && normalizeIdNumber(o.idNum) == tId) ||
            (tName.isNotEmpty && normalizeName(o.name) == tName) ||
            (tCore.length >= 6 && stripAcademicTitles(o.name) == tCore)) {
          return o;
        }
      }
      return null;
    }

    final crossDoc = crossMatchFor(expected.name, expected.idNum);
    if (crossDoc != null) {
      return SignerIdentityCheckResult(
        ok: false,
        docName: expected.name.isEmpty ? '-' : expected.name,
        docId: expected.idNum.isEmpty ? '-' : expected.idNum,
        userName: activeName.isEmpty ? '-' : activeName,
        userId: activeId.isEmpty ? '-' : activeId,
        message:
            'Gagal Menandatangani: Ketidaksesuaian Jabatan: ${crossDoc.name} terdaftar sebagai ${roleLabel(crossDoc.role)}, bukan ${roleLabel(role)}.',
      );
    }

    final expectedFmt =
        validateOfficialIdFormat(role: role, rawId: expected.idNum);
    if (!expectedFmt.ok) {
      return SignerIdentityCheckResult(
        ok: false,
        docName: expected.name.isEmpty ? '-' : expected.name,
        docId: expected.idNum.isEmpty ? '-' : expected.idNum,
        userName: activeName.isEmpty ? '-' : activeName,
        userId: activeId.isEmpty ? '-' : activeId,
        message: 'Gagal Menandatangani: ${expectedFmt.message}',
      );
    }

    if (role == 'wadek') {
      final wadList = officialsForRole('wadek');
      if (wadList.isNotEmpty &&
          normalizeName(expected.name) != normalizeName(wadList.first.name)) {
        return SignerIdentityCheckResult(
          ok: false,
          docName: expected.name.isEmpty ? '-' : expected.name,
          docId: expected.idNum.isEmpty ? '-' : expected.idNum,
          userName: activeName.isEmpty ? '-' : activeName,
          userId: activeId.isEmpty ? '-' : activeId,
          message:
              'Gagal Menandatangani: Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${wadList.first.name}"), bukan "${expected.name.isEmpty ? '-' : expected.name}".',
        );
      }
    }

    final ok = expected.name.isNotEmpty &&
        expected.idNum.isNotEmpty &&
        activeName.isNotEmpty &&
        activeId.isNotEmpty &&
        normalizeName(expected.name) == normalizeName(activeName) &&
        normalizeIdNumber(expected.idNum) == normalizeIdNumber(activeId);

    if (!ok) {
      final docNameDisp = expected.name.isEmpty ? '-' : expected.name;
      final docIdDisp = expected.idNum.isEmpty ? '-' : expected.idNum;
      final userNameDisp = activeName.isEmpty ? '-' : activeName;
      final userIdDisp = activeId.isEmpty ? '-' : activeId;
      return SignerIdentityCheckResult(
        ok: false,
        docName: docNameDisp,
        docId: docIdDisp,
        userName: userNameDisp,
        userId: userIdDisp,
        message:
            'Gagal Menandatangani: Identitas penanda tangan pada surat tidak sesuai dengan akun Anda. Tercantum di surat: $docNameDisp ($docIdDisp), sedangkan akun aktif Anda: $userNameDisp ($userIdDisp).',
      );
    }

    return SignerIdentityCheckResult(
      ok: true,
      docName: expected.name,
      docId: expected.idNum,
      userName: activeName,
      userId: activeId,
    );
  }

  static SubmissionIdentityValidationResult validateSubmissionIdentities({
    required String secretaryName,
    required String secretaryNim,
    required String submitterName,
    required String submitterNim,
    required UserProfile activeUser,
  }) {
    final secBind = validateOfficialRoleBinding(
      expectedRole: 'sekretaris',
      name: secretaryName,
      idNum: secretaryNim,
    );

    AuthorityOfficial? verifiedSec = secBind.official;
    if (verifiedSec == null &&
        activeUser.role == 'sekretaris' &&
        validateOfficialIdFormat(role: 'sekretaris', rawId: secretaryNim).ok &&
        findOfficialInAnyRole(name: secretaryName, idNum: secretaryNim) == null &&
        normalizeName(secretaryName) == normalizeName(activeUser.name) &&
        normalizeIdNumber(secretaryNim) == normalizeIdNumber(activeUser.idNum)) {
      verifiedSec = AuthorityOfficial(
        role: 'sekretaris',
        name: activeUser.name.trim(),
        idNum: activeUser.idNum.trim(),
      );
    }

    if (verifiedSec == null) {
      return SubmissionIdentityValidationResult(
        ok: false,
        message: secBind.message,
      );
    }

    if (activeUser.role == 'sekretaris' &&
        (normalizeName(verifiedSec.name) != normalizeName(activeUser.name) ||
            normalizeIdNumber(verifiedSec.idNum) !=
                normalizeIdNumber(activeUser.idNum))) {
      return SubmissionIdentityValidationResult(
        ok: false,
        message:
            'Identitas Sekretaris di surat (${verifiedSec.name} · ${verifiedSec.idNum}) tidak sesuai dengan akun aktif Anda (${activeUser.name} · ${activeUser.idNum}).',
      );
    }

    final subBind = validateOfficialRoleBinding(
      expectedRole: 'ketua_pelaksana',
      name: submitterName,
      idNum: submitterNim,
    );
    AuthorityOfficial? verifiedSub = subBind.official;
    if (verifiedSub == null &&
        activeUser.role == 'ketua_pelaksana' &&
        validateOfficialIdFormat(role: 'ketua_pelaksana', rawId: submitterNim)
            .ok &&
        findOfficialInAnyRole(name: submitterName, idNum: submitterNim) == null &&
        normalizeName(submitterName) == normalizeName(activeUser.name) &&
        normalizeIdNumber(submitterNim) == normalizeIdNumber(activeUser.idNum)) {
      verifiedSub = AuthorityOfficial(
        role: 'ketua_pelaksana',
        name: activeUser.name.trim(),
        idNum: activeUser.idNum.trim(),
      );
    }

    if (verifiedSub == null) {
      return SubmissionIdentityValidationResult(
        ok: false,
        message: subBind.message,
      );
    }

    if (activeUser.role == 'ketua_pelaksana' &&
        (normalizeName(verifiedSub.name) != normalizeName(activeUser.name) ||
            normalizeIdNumber(verifiedSub.idNum) !=
                normalizeIdNumber(activeUser.idNum))) {
      return SubmissionIdentityValidationResult(
        ok: false,
        message:
            'Identitas Ketua Pelaksana di surat (${verifiedSub.name} · ${verifiedSub.idNum}) tidak sesuai dengan akun aktif Anda (${activeUser.name} · ${activeUser.idNum}).',
      );
    }

    return SubmissionIdentityValidationResult(
      ok: true,
      canonicalSecretary: verifiedSec,
      canonicalSubmitter: verifiedSub,
    );
  }
}
