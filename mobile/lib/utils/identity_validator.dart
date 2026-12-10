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

  static String normalizeName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  static String normalizeIdNumber(String id) {
    return id.replaceAll(RegExp(r'[\s.\-,]+'), '').trim().toUpperCase();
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

  static List<AuthorityOfficial> officialsForRole(String role) {
    final map = <String, AuthorityOfficial>{};
    for (final o in _defaultOfficials.where((o) => o.role == role)) {
      map['${o.role}:${normalizeIdNumber(o.idNum)}'] = o;
    }
    for (final o in _syncedOfficials.where((o) => o.role == role)) {
      map['${o.role}:${normalizeIdNumber(o.idNum)}'] = o;
    }
    return map.values.toList();
  }

  static AuthorityOfficial? findRegisteredOfficial({
    required String role,
    required String name,
    required String idNum,
  }) {
    final targetName = normalizeName(name);
    final targetId = normalizeIdNumber(idNum);
    if (targetName.isEmpty || targetId.isEmpty) return null;
    for (final official in officialsForRole(role)) {
      if (normalizeName(official.name) == targetName &&
          normalizeIdNumber(official.idNum) == targetId) {
        return official;
      }
    }
    return null;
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

  static SignerIdentityCheckResult checkExactSignerIdentity({
    required LetterDocument doc,
    required UserProfile user,
    String? roleOverride,
  }) {
    final role = roleOverride ?? user.role;
    final expected = expectedSignerForRole(doc, role);
    final activeName = user.name.trim();
    final activeId = user.idNum.trim();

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
    final secMatch = findRegisteredOfficial(
      role: 'sekretaris',
      name: secretaryName,
      idNum: secretaryNim,
    );

    AuthorityOfficial? verifiedSec = secMatch;
    if (verifiedSec == null &&
        activeUser.role == 'sekretaris' &&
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
        message:
            'Identitas Sekretaris ("${secretaryName.trim()} · ${secretaryNim.trim()}") tidak cocok dengan pejabat terdaftar pada peran Sekretaris.',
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

    final subMatch = findRegisteredOfficial(
      role: 'ketua_pelaksana',
      name: submitterName,
      idNum: submitterNim,
    );
    AuthorityOfficial? verifiedSub = subMatch;
    if (verifiedSub == null &&
        activeUser.role == 'ketua_pelaksana' &&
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
        message:
            'Identitas Ketua Pelaksana ("${submitterName.trim()} · ${submitterNim.trim()}") tidak cocok dengan pejabat terdaftar pada peran Ketua Pelaksana.',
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
