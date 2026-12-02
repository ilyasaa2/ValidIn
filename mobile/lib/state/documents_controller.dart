import 'package:flutter/foundation.dart';
import '../core/api_exception.dart';
import '../data/models.dart';
import '../data/validin_repository.dart';
import 'ui_state.dart';

class ActionFeedback<T> {
  final T? data;
  final String? errorMessage;

  const ActionFeedback({this.data, this.errorMessage});
  bool get isOk => errorMessage == null;
}

class DocumentsController extends ChangeNotifier {
  DocumentsController(this._repo);

  final ValidInRepository _repo;
  UiState<List<LetterDocument>> state = const Idle();
  String? selectedPassDocId;

  List<LetterDocument>? get _current => switch (state) {
        Success(:final data) => data,
        Loading(:final previous) => previous,
        Failure(:final previous) => previous,
        Idle() => null,
      };

  List<LetterDocument> get currentDocs =>
      List.unmodifiable(_current ?? const <LetterDocument>[]);

  bool get isFromCache => switch (state) {
        Success(:final fromCache) => fromCache,
        _ => false,
      };

  LetterDocument? getDocById(String id) {
    final list = _current;
    if (list == null) return null;
    for (final d in list) {
      if (d.id == id) return d;
    }
    return null;
  }

  void selectPassDoc(String? docId) {
    selectedPassDocId = docId;
    notifyListeners();
  }

  Future<void> load({String? status, String? type}) async {
    state = Loading(previous: _current);
    notifyListeners();
    try {
      final fetched = await _repo.documents(status: status, type: type);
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

  void prependOrReplaceLocal(LetterDocument doc) {
    final base = List<LetterDocument>.from(_current ?? const []);
    final idx = base.indexWhere((d) => d.id == doc.id);
    if (idx != -1) {
      base[idx] = doc;
    } else {
      base.insert(0, doc);
    }
    final prevFromCache = switch (state) {
      Success(:final fromCache) => fromCache,
      _ => false,
    };
    final prevSaved = switch (state) {
      Success(:final savedAt) => savedAt,
      _ => DateTime.now(),
    };
    state = Success(base, fromCache: prevFromCache, savedAt: prevSaved);
    notifyListeners();
  }

  Future<ActionFeedback<LetterDocument>> approve(
    LetterDocument currentDoc,
    String role, {
    String? dispositionNote,
  }) async {
    try {
      final updated = await _repo.approveDocument(
        currentDoc.id,
        role,
        dispositionNote: dispositionNote,
      );
      final merged = updated.copyWith(
        attachmentName: updated.attachmentName.isNotEmpty
            ? updated.attachmentName
            : currentDoc.attachmentName,
        attachmentSizeBytes:
            updated.attachmentSizeBytes ?? currentDoc.attachmentSizeBytes,
      );
      prependOrReplaceLocal(merged);
      return ActionFeedback(data: merged);
    } on ApiException catch (e) {
      return ActionFeedback(errorMessage: e.message);
    }
  }

  Future<ActionFeedback<LetterDocument>> reject(
    LetterDocument currentDoc,
    String role,
    String reason,
  ) async {
    try {
      final updated = await _repo.rejectDocument(currentDoc.id, role, reason);
      prependOrReplaceLocal(updated);
      return ActionFeedback(data: updated);
    } on ApiException catch (e) {
      return ActionFeedback(errorMessage: e.message);
    }
  }

  Future<ActionFeedback<LetterDocument>> edit(
    LetterDocument currentDoc,
    Map<String, dynamic> payload,
  ) async {
    try {
      final updated = await _repo.updateDocument(currentDoc.id, payload);
      final merged = updated.copyWith(
        attachmentName: updated.attachmentName.isNotEmpty
            ? updated.attachmentName
            : currentDoc.attachmentName,
        attachmentSizeBytes:
            updated.attachmentSizeBytes ?? currentDoc.attachmentSizeBytes,
      );
      prependOrReplaceLocal(merged);
      return ActionFeedback(data: merged);
    } on ApiException catch (e) {
      return ActionFeedback(errorMessage: e.message);
    }
  }

  Future<ActionFeedback<bool>> delete(String id) async {
    try {
      await _repo.deleteDocument(id);
      final base = List<LetterDocument>.from(_current ?? const [])
        ..removeWhere((d) => d.id == id);
      if (selectedPassDocId == id) {
        selectedPassDocId = null;
      }
      state = Success(base, fromCache: false, savedAt: DateTime.now());
      notifyListeners();
      return const ActionFeedback(data: true);
    } on ApiException catch (e) {
      return ActionFeedback(errorMessage: e.message);
    }
  }

  void reset() {
    state = const Idle();
    selectedPassDocId = null;
    notifyListeners();
  }
}
