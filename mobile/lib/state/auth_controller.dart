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

  Future<UserProfile?> adminCreateUser({
    required String name,
    required String idNum,
    required String password,
    String role = 'sekretaris',
    String email = '',
    String title = '',
  }) async {
    if (submitting) return null;
    fieldErrors = {};
    errorMessage = null;

    if (currentRole != 'admin') {
      errorMessage = 'Hanya Administrator ValidIn yang berhak mendaftarkan akun.';
      notifyListeners();
      return null;
    }

    final isStudentRole = role == 'sekretaris' ||
        role == 'ketua_pelaksana' ||
        role == 'ketua_himatif';
    final cleanId =
        isStudentRole ? idNum.replaceAll(RegExp(r'\D'), '') : idNum.trim();

    if (name.trim().length < 3) {
      fieldErrors['name'] = 'Nama lengkap minimal 3 karakter.';
    }
    if (isStudentRole && !RegExp(r'^[0-9]{10}$').hasMatch(cleanId)) {
      fieldErrors['idNum'] = 'NPM mahasiswa harus tepat 10 digit angka.';
    } else if (!isStudentRole && cleanId.length < 5) {
      fieldErrors['idNum'] = 'NIP / Kode akun minimal 5 karakter.';
    }
    if (password.length < 6) {
      fieldErrors['password'] = 'PIN / Kata sandi minimal 6 karakter.';
    }
    if (fieldErrors.isNotEmpty) {
      errorMessage = 'Lengkapi data akun baru dengan benar.';
      notifyListeners();
      return null;
    }

    submitting = true;
    notifyListeners();
    try {
      final created = await _repo.adminCreateUser(
        name: name,
        idNum: cleanId,
        password: password,
        role: role,
        email: email,
        title: title,
      );
      errorMessage = null;
      return created;
    } on ValidationException catch (e) {
      fieldErrors = e.errors.map(
        (k, v) => MapEntry(k, v.isNotEmpty ? v.first : e.message),
      );
      errorMessage = e.message;
      return null;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return null;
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
