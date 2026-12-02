import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import 'ai_models.dart';
import 'ai_repository.dart';

class AiChatController extends ChangeNotifier {
  AiChatController(this._repo);

  final AiRepository _repo;
  bool _disposed = false;

  bool loading = true;
  bool sending = false;
  String? error;
  int? conversationId;
  List<AiMessage> messages = const [];
  List<AiConversationSummary> history = const [];

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Buka percakapan terakhir (kalau ada).
  Future<void> init() async {
    try {
      history = await _repo.conversations();
      if (history.isNotEmpty) {
        conversationId = history.first.id;
        messages = await _repo.messages(conversationId!);
      }
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> open(int id) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      messages = await _repo.messages(id);
      conversationId = id;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  void newChat() {
    conversationId = null;
    messages = const [];
    error = null;
    notifyListeners();
  }

  Future<void> refreshHistory() async {
    try {
      history = await _repo.conversations();
      notifyListeners();
    } on ApiException {
      // riwayat boleh basi sementara
    }
  }

  Future<void> deleteConversation(int id) async {
    try {
      await _repo.delete(id);
      history = history.where((h) => h.id != id).toList();
      if (conversationId == id) newChat();
      notifyListeners();
    } on ApiException catch (e) {
      error = e.message;
      notifyListeners();
    }
  }

  /// Mengembalikan teks yang gagal terkirim (agar bisa dimasukkan lagi ke kolom ketik), atau null bila sukses.
  Future<String?> send(String text, {PlatformFile? file}) async {
    final content = text.trim();
    if ((content.isEmpty && file == null) || sending) return null;

    error = null;
    sending = true;
    final temp = AiMessage(id: -DateTime.now().millisecondsSinceEpoch, role: 'user', content: file == null ? content : '[Lampiran: ${file.name}]${content.isEmpty ? '' : '\n$content'}', pending: true);
    messages = [...messages, temp];
    notifyListeners();

    try {
      conversationId ??= await _repo.create();
      final r = await _repo.send(conversationId!, content, file: file);
      messages = [...messages.where((m) => m.id != temp.id), r.user, r.assistant];
      sending = false;
      notifyListeners();
      refreshHistory();
      return null;
    } on ApiException catch (e) {
      messages = messages.where((m) => m.id != temp.id).toList();
      error = e.message;
      sending = false;
      notifyListeners();
      return content;
    }
  }
}
