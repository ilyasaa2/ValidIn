import 'package:flutter_test/flutter_test.dart';
import 'package:validin_mobile/data/models.dart';
import 'package:validin_mobile/utils/identity_validator.dart';

void main() {
  test('normalizeName trims whitespace and lowercases cleanly', () {
    expect(
      IdentityValidator.normalizeName('  HANIF   Abdillah  Alatas '),
      'hanif abdillah alatas',
    );
    expect(
      IdentityValidator.normalizeName('HANIF ABDILLAH AZIZ'),
      'hanif abdillah aziz',
    );
  });

  test('rejects partial/similar name HANIF ABDILLAH AZIZ (2410506001) vs Hanif Abdillah Alatas (2420506041)', () {
    final doc = LetterDocument(
      id: 'DOC-ID-TEST',
      regNumber: '001/E/PH/HIMATIF/UNTIDAR/XII/2026',
      title: 'Surat Uji Validasi Identitas',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Uji Keamanan',
      location: 'Ruang E.03',
      eventDate: 'Minggu, 20 Desember 2026',
      eventTime: '08.00 - 12.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'HANIF ABDILLAH AZIZ',
      secretaryNim: '2410506001',
      contactPerson: '6285184709553',
      status: 'menunggu_sekretaris',
      qrToken: 'tok-test',
      dispositionNote: '',
    );

    const user = UserProfile(
      role: 'sekretaris',
      name: 'Hanif Abdillah Alatas',
      idNum: '2420506041',
      roleLabel: 'Sekretaris Panitia',
      dept: 'FT UNTIDAR',
      dutyDesc: 'Sekretaris',
    );

    final res = IdentityValidator.checkExactSignerIdentity(
      doc: doc,
      user: user,
      roleOverride: 'sekretaris',
    );
    expect(res.ok, isFalse);
    expect(res.message, contains('HANIF ABDILLAH AZIZ (2410506001)'));
    expect(res.message, contains('Hanif Abdillah Alatas (2420506041)'));
  });

  test('rejects 1-character surname difference even if NPM matches', () {
    final doc = LetterDocument(
      id: 'DOC-ID-TEST-2',
      regNumber: '002/E/PH/HIMATIF/UNTIDAR/XII/2026',
      title: 'Surat Uji 1 Huruf',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Uji 1 Huruf',
      location: 'Ruang E.03',
      eventDate: 'Minggu, 20 Desember 2026',
      eventTime: '08.00 - 12.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alataz',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
      status: 'menunggu_sekretaris',
      qrToken: 'tok-test-2',
      dispositionNote: '',
    );

    const user = UserProfile(
      role: 'sekretaris',
      name: 'Hanif Abdillah Alatas',
      idNum: '2420506041',
      roleLabel: 'Sekretaris Panitia',
      dept: 'FT UNTIDAR',
      dutyDesc: 'Sekretaris',
    );

    final res = IdentityValidator.checkExactSignerIdentity(
      doc: doc,
      user: user,
    );
    expect(res.ok, isFalse);
  });

  test('accepts exact full name + punctuated NIP/NPM normalized accurately', () {
    final doc = LetterDocument(
      id: 'DOC-ID-TEST-3',
      regNumber: '003/E/PH/HIMATIF/UNTIDAR/XII/2026',
      title: 'Surat Uji Valid',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Uji Valid',
      location: 'Ruang E.03',
      eventDate: 'Minggu, 20 Desember 2026',
      eventTime: '08.00 - 12.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: '  HANIF ABDILLAH   ALATAS ',
      secretaryNim: '2420.506.041',
      contactPerson: '6285184709553',
      status: 'menunggu_sekretaris',
      qrToken: 'tok-test-3',
      dispositionNote: '',
    );

    const user = UserProfile(
      role: 'sekretaris',
      name: 'Hanif Abdillah Alatas',
      idNum: '2420506041',
      roleLabel: 'Sekretaris Panitia',
      dept: 'FT UNTIDAR',
      dutyDesc: 'Sekretaris',
    );

    final res = IdentityValidator.checkExactSignerIdentity(
      doc: doc,
      user: user,
    );
    expect(res.ok, isTrue);
  });

  test('detects swapped role binding across signature columns with explicit error', () {
    final res = IdentityValidator.validateOfficialRoleBinding(
      expectedRole: 'ketua_pelaksana',
      name: 'Naufal Miftakhul Siddiq',
      idNum: '2440506060',
    );
    expect(res.ok, isFalse);
    expect(
      res.message,
      'Ketidaksesuaian Jabatan: Naufal Miftakhul Siddiq terdaftar sebagai Ketua HIMATIF, bukan Ketua Pelaksana.',
    );
  });

  test('enforces exact faculty academic title and 18-digit NIP / 10-digit NPM structure', () {
    final missingTitle = IdentityValidator.validateOfficialRoleBinding(
      expectedRole: 'wadek',
      name: 'Sigit Iswahyudi',
      idNum: '197510302021211005',
    );
    expect(missingTitle.ok, isFalse);
    expect(missingTitle.message, contains('Gelar Akademik'));

    final spacedValidTitle = IdentityValidator.validateOfficialRoleBinding(
      expectedRole: 'wadek',
      name: '  Dr.   Sigit   Iswahyudi,   S.T.,   M.T. ',
      idNum: '197510302021211005',
    );
    expect(spacedValidTitle.ok, isTrue);

    final badNipLen = IdentityValidator.validateOfficialIdFormat(
      role: 'wadek',
      rawId: '1975103020212110',
    );
    expect(badNipLen.ok, isFalse);
    expect(badNipLen.message, contains('18 digit'));

    final letterNpm = IdentityValidator.validateOfficialIdFormat(
      role: 'sekretaris',
      rawId: '242050604A',
    );
    expect(letterNpm.ok, isFalse);
    expect(letterNpm.message, contains('tidak boleh mengandung huruf'));
  });

  test('withholds approval seal render when signer identity fails academic title or binding validation', () {
    final badStampDoc = LetterDocument(
      id: 'DOC-STAMP-TEST',
      regNumber: '004/E/PH/HIMATIF/UNTIDAR/XII/2026',
      title: 'Surat Permohonan Uji Validasi Stempel Resmi',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Workshop Validasi Stempel Resmi',
      location: 'Auditorium Gedung FT 01 Lantai 3',
      eventDate: 'Minggu, 20 Desember 2026',
      eventTime: '08.00 - 12.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
      status: 'disetujui',
      qrToken: 'tok-stamp-test',
      dispositionNote: 'ACC',
      pembinaApproval: ApprovalStage(
        by: 'Sigit Iswahyudi',
        npmOrNip: '197510302021211005',
        at: '10 Desember 2026',
      ),
    );
    final seal = IdentityValidator.resolveVerifiedApprovalStamp(
      doc: badStampDoc,
      role: 'wadek',
    );
    expect(seal.hasApproval, isTrue);
    expect(seal.verified, isFalse);
  });
}
