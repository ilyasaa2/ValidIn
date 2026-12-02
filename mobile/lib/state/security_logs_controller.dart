import 'package:flutter/foundation.dart';
import '../core/api_exception.dart';
import '../data/models.dart';
import '../data/validin_repository.dart';
import 'ui_state.dart';

class QrVerifyOutcome {
  final LetterDocument? document;
  final bool notFound;
  final String? networkError;

  const QrVerifyOutcome({
    this.document,
    this.notFound = false,
    this.networkError,
  });
}

class SecurityLogsController extends ChangeNotifier {
  SecurityLogsController(this._repo);

  final ValidInRepository _repo;
  UiState<List<SecurityScanLog>> state = const Idle();

  List<SecurityScanLog>? get _current => switch (state) {
        Success(:final data) => data,
        Loading(:final previous) => previous,
        Failure(:final previous) => previous,
        Idle() => null,
      };

  List<SecurityScanLog> get currentLogs =>
      List.unmodifiable(_current ?? const <SecurityScanLog>[]);

  Future<void> load() async {
    state = Loading(previous: _current);
    notifyListeners();
    try {
      final fetched = await _repo.securityLogs();
      state = Success(
        fetched.data,
        fromCache: fetched.fromCache,
        savedAt: fetched.savedAt,
      );
    } on ApiException catch (e) {
      state = Failure(e.message, previous: _current);
    }
    notifyListeners();
  }

  Future<QrVerifyOutcome> verifyQr(String rawInput) async {
    try {
      final doc = await _repo.verifyQrToken(rawInput);
      if (doc == null) {
        return const QrVerifyOutcome(notFound: true);
      }
      return QrVerifyOutcome(document: doc);
    } on ApiException catch (e) {
      return QrVerifyOutcome(networkError: e.message);
    }
  }

  Future<String?> recordScan(SecurityScanLog log) async {
    try {
      final saved = await _repo.recordSecurityLog(log);
      final updated = [saved, ...(_current ?? const <SecurityScanLog>[])];
      state = Success(updated, fromCache: false, savedAt: DateTime.now());
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  void reset() {
    state = const Idle();
    notifyListeners();
  }
}
