import 'package:flutter/foundation.dart';
import '../core/api_exception.dart';
import '../data/models.dart';
import '../data/validin_repository.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._repo) {
    _repo.api.onUnauthorized = _handleUnauthorizedFromApi;
  }

  final ValidInRepository _repo;

  bool restoring = true;
  bool submitting = false;
  UserProfile? user;
  bool guestMode = false;
  String? errorMessage;
  Map<String, String> fieldErrors = {};

  bool get loggedIn => user != null;
  bool get isGuestMode => guestMode && user == null;
  bool get canEnterApp => loggedIn || guestMode;
  String get currentRole => user?.role ?? (guestMode ? 'publik' : '');

  UserProfile get activeProfile {
    if (user != null) return user!;
    if (guestMode) {
      return const UserProfile(
        role: 'publik',
        name: 'Tamu Verifikasi Publik',
        idNum: 'Akses Cek QR',
        roleLabel: 'Verifikasi QR',
        dept: 'Fakultas Teknik UNTIDAR',
        dutyDesc: 'Memindai dan memeriksa keabsahan QR surat resmi.',
      );
    }
    return const UserProfile(
      role: 'sekretaris',
      name: 'Belum Masuk',
      idNum: '-',
      roleLabel: 'Tamu',
      dept: 'Fakultas Teknik UNTIDAR',
      dutyDesc: 'Masuk dengan akun terdaftar untuk mengelola surat.',
    );
  }

  Future<void> restore() async {
    restoring = true;
    notifyListeners();
    try {
      user = await _repo.restoreSession();
    } catch (_) {
      user = null;
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (errorMessage != null || fieldErrors.isNotEmpty) {
      errorMessage = null;
      fieldErrors = {};
      notifyListeners();
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    if (submitting) return false;
    fieldErrors = {};
    errorMessage = null;

    if (identifier.trim().isEmpty) {
      fieldErrors['identifier'] = 'NPM/NIP/Email wajib diisi.';
    }
    if (password.isEmpty) {
      fieldErrors['password'] = 'PIN / Kata sandi wajib diisi.';
    }
    if (fieldErrors.isNotEmpty) {
      errorMessage = 'Periksa kembali NPM/NIP dan kata sandi Anda.';
      notifyListeners();
      return false;
    }

    submitting = true;
    notifyListeners();
    try {
      user = await _repo.login(identifier, password);
      guestMode = false;
      errorMessage = null;
      return true;
    } on ValidationException catch (e) {
      fieldErrors = e.errors.map(
        (k, v) => MapEntry(k, v.isNotEmpty ? v.first : e.message),
      );
      errorMessage = e.message;
      return false;
    } on RateLimitException catch (e) {
      final waitInfo = e.retryAfterSeconds != null
          ? ' (coba lagi dalam ${e.retryAfterSeconds} detik)'
          : '';
      errorMessage = '${e.message}$waitInfo';
      return false;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<bool> registerStudent({
    required String name,
    required String npm,
    required String password,
    String role = 'sekretaris',
  }) async {
    if (submitting) return false;
    fieldErrors = {};
    errorMessage = null;

    if (name.trim().length < 3) {
      fieldErrors['name'] = 'Nama lengkap minimal 3 karakter.';
    }
    if (!RegExp(r'^[0-9]{10}$').hasMatch(npm.trim())) {
      fieldErrors['npm'] = 'NPM mahasiswa harus tepat 10 digit angka.';
    }
    if (password.length < 6) {
      fieldErrors['password'] = 'PIN / Kata sandi minimal 6 karakter.';
    }
    if (fieldErrors.isNotEmpty) {
      errorMessage = 'Lengkapi data pendaftaran mahasiswa dengan benar.';
      notifyListeners();
      return false;
    }

    submitting = true;
    notifyListeners();
    try {
      user = await _repo.registerStudent(
        name: name,
        npm: npm,
        password: password,
        role: role,
      );
      guestMode = false;
      errorMessage = null;
      return true;
    } on ValidationException catch (e) {
      fieldErrors = e.errors.map(
        (k, v) => MapEntry(k, v.isNotEmpty ? v.first : e.message),
      );
      errorMessage = e.message;
      return false;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  void enterGuestVerifyMode() {
    guestMode = true;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> logout({bool clearQueue = false}) async {
    await _repo.logout(revokeRemote: true, clearQueue: clearQueue);
    user = null;
    guestMode = false;
    errorMessage = null;
    fieldErrors = {};
    notifyListeners();
  }

  void _handleUnauthorizedFromApi() {
    _repo.clearLocalSession(preserveQueue: true);
    user = null;
    guestMode = false;
    errorMessage = 'Sesi tidak valid, silakan login kembali.';
    notifyListeners();
  }
}
