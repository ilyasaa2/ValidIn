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
}
