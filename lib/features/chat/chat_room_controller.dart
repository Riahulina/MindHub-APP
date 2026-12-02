import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import '../../core/offline_cache.dart';
import 'chat_models.dart';
import 'chat_repository.dart';

/// Satu ruang chat. Pesan disimpan TERBARU DULU (index 0 = paling baru).
/// Pesan baru diambil dengan polling tiap 3 detik selama layar terbuka dan aplikasi di depan.
class ChatRoomController extends ChangeNotifier {
  ChatRoomController(this._repo, this.conversationId, this.myId);

  static const pollInterval = Duration(seconds: 3);

  final ChatRepository _repo;
  final int conversationId;
  final int myId;

  bool _disposed = false;
  Timer? _timer;
  bool _foreground = true;
  bool _polling = false;
  int _page = 1;
  int _tempId = -1;

  bool loading = true;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;
  ConversationItem? info;
  List<ChatMessage> messages = const [];
  ChatMessage? replyTo;

  bool get _hasSending =>
      messages.any((m) => m.isPending && m.state == SendState.sending);

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    Net.instance.removeListener(_onNet);
    super.dispose();
  }

  String get _outboxKey => 'outbox:$conversationId';

  /// Simpan antrean pesan teks yang belum terkirim, supaya selamat walau aplikasi ditutup.
  Future<void> _saveOutbox() async {
    final q = messages
        .where((m) => m.queued && m.isPending)
        .toList()
        .reversed
        .toList();
    if (q.isEmpty) {
      await OfflineCache.delete(_outboxKey);
    } else {
      await OfflineCache.write(_outboxKey, [
        for (final m in q)
          {
            'body': m.body,
            'reply_to': m.replyToId,
            'reply_body': m.replyBody,
            'reply_sender': m.replySenderId,
            'at': m.sentAt?.toIso8601String(),
          },
      ]);
    }
  }

  Future<void> _loadOutbox() async {
    final saved = await OfflineCache.read(_outboxKey);
    if (saved is! List || saved.isEmpty) return;
    final restored = <ChatMessage>[];
    for (final e in saved) {
      if (e is! Map) continue;
      restored.add(
        ChatMessage(
          id: _tempId--,
          senderId: myId,
          type: 'text',
          body: e['body'] as String?,
          sentAt:
              DateTime.tryParse((e['at'] ?? '').toString()) ??
              DateTime.now().toUtc(),
          replyToId: (e['reply_to'] as num?)?.toInt(),
          replyBody: e['reply_body'] as String?,
          replySenderId: (e['reply_sender'] as num?)?.toInt(),
          state: SendState.failed,
          queued: true,
        ),
      );
    }
    // index 0 = terbaru, jadi yang paling baru dikirim di urutan terakhir.
    messages = [
      ...restored.reversed,
      ...messages.where((m) => !(m.queued && m.isPending)),
    ];
  }

  /// Kirim antrean (berurutan, dari yang paling lama) begitu koneksi kembali.
  bool _flushing = false;
  Future<void> flushQueue() async {
    if (_flushing || _disposed || !Net.instance.online) return;
    _flushing = true;
    try {
      while (!_disposed && Net.instance.online) {
        final next = messages
            .where(
              (m) => m.queued && m.isPending && m.state == SendState.failed,
            )
            .toList();
        if (next.isEmpty) break;
        final m = next.last; // paling lama
        m.state = SendState.sending;
        notifyListeners();
        await _deliver(m);
        if (m.queued && m.state == SendState.failed) break; // masih offline
      }
    } finally {
      _flushing = false;
    }
  }

  void _onNet() {
    if (Net.instance.online) flushQueue();
  }

  Future<void> init() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait<Object>([
        _repo.conversation(conversationId),
        _repo.messages(conversationId),
      ]);
      info = results[0] as ConversationItem;
      final page = results[1] as ({List<ChatMessage> items, bool hasMore});
      messages = page.items;
      hasMore = page.hasMore;
      _page = 1;
      _markReadIfNeeded();
      _startTimer();
      await _loadOutbox();
      Net.instance.removeListener(_onNet);
      Net.instance.addListener(_onNet);
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
    if (error == null) flushQueue();
  }

  void setForeground(bool v) {
    _foreground = v;
    if (v) {
      poll();
      _startTimer();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _startTimer() {
    if (_timer != null || !_foreground || _disposed) return;
    _timer = Timer.periodic(pollInterval, (_) => poll());
  }

  /// Ambil halaman terbaru lalu gabungkan: pesan baru masuk, centang terbaca diperbarui,
  /// pesan yang dihapus lawan bicara hilang. Pesan yang masih dikirim tidak disentuh.
  Future<void> poll() async {
    if (_polling || loading || error != null || _hasSending) return;
    _polling = true;
    try {
      final page = await _repo.messages(conversationId);
      if (_disposed) return;
      final fetched = page.items;
      final fetchedIds = fetched.map((m) => m.id).toSet();
      final oldestFetched = fetched.isEmpty
          ? 0
          : fetched.map((m) => m.id).reduce((a, b) => a < b ? a : b);
      final knownIds = messages
          .where((m) => !m.isPending)
          .map((m) => m.id)
          .toSet();
      final hadNewIncoming = fetched.any(
        (m) => !knownIds.contains(m.id) && m.senderId != myId,
      );

      final byId = {
        for (final m in messages)
          if (!m.isPending) m.id: m,
      };
      final merged = <ChatMessage>[];
      for (final m in fetched) {
        final old = byId[m.id];
        if (old != null) {
          old.readByOther = m.readByOther;
          merged.add(old);
        } else {
          merged.add(m);
        }
      }
      // Pesan lama di luar jendela halaman 1 dipertahankan; di dalam jendela tapi tak ada lagi = dihapus.
      final older = messages.where(
        (m) =>
            !m.isPending &&
            !fetchedIds.contains(m.id) &&
            (page.hasMore ? m.id < oldestFetched : false),
      );
      final pending = messages.where((m) => m.isPending).toList()
        ..sort((a, b) => a.id.compareTo(b.id));

      merged.sort((a, b) => b.id.compareTo(a.id));
      messages = [...pending, ...merged, ...older];
      if (hadNewIncoming) _markReadIfNeeded();
      notifyListeners();
    } on ApiException {
      // Polling gagal: coba lagi pada putaran berikutnya, tanpa mengganggu layar.
    } finally {
      _polling = false;
    }
  }

  Future<void> loadOlder() async {
    if (loadingMore || !hasMore || loading) return;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _repo.messages(conversationId, page: _page + 1);
      final have = messages.map((m) => m.id).toSet();
      messages = [
        ...messages,
        ...page.items.where((m) => !have.contains(m.id)),
      ];
      _page += 1;
      hasMore = page.hasMore;
    } on ApiException {
      // Biarkan; pengguna bisa menggulir lagi untuk mencoba.
    }
    loadingMore = false;
    notifyListeners();
  }

  void _markReadIfNeeded() {
    _repo.markRead(conversationId).catchError((_) {});
  }

  // ---- membalas ----
  void setReplyTo(ChatMessage? m) {
    replyTo = (m != null && m.isPending) ? null : m;
    notifyListeners();
  }

  // ---- mengirim ----
  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final r = replyTo;
    final temp = ChatMessage(
      id: _tempId--,
      senderId: myId,
      type: 'text',
      body: body,
      sentAt: DateTime.now().toUtc(),
      replyToId: r?.id,
      replyBody: r?.preview,
      replySenderId: r?.senderId,
      state: SendState.sending,
    );
    messages = [temp, ...messages];
    replyTo = null;
    notifyListeners();
    await _deliver(temp);
  }

  /// Kirim foto / dokumen (teks di kotak pesan ikut sebagai keterangan).
  Future<void> sendFile(
    PlatformFile file,
    int size, {
    String caption = '',
  }) async {
    final body = caption.trim();
    final r = replyTo;
    final mime = mimeFromName(file.name);
    final temp = ChatMessage(
      id: _tempId--,
      senderId: myId,
      type: mime.startsWith('image/') ? 'image' : 'document',
      body: body.isEmpty ? null : body,
      sentAt: DateTime.now().toUtc(),
      replyToId: r?.id,
      replyBody: r?.preview,
      replySenderId: r?.senderId,
      attachments: [
        ChatAttachment(name: file.name, mime: mime, size: size, local: file),
      ],
      state: SendState.sending,
    );
    messages = [temp, ...messages];
    replyTo = null;
    notifyListeners();
    await _deliver(temp);
  }

  Future<void> retry(ChatMessage temp) async {
    if (temp.state != SendState.failed) return;
    temp.state = SendState.sending;
    notifyListeners();
    await _deliver(temp);
  }

  void discard(ChatMessage temp) {
    messages = messages.where((m) => m != temp).toList();
    _saveOutbox();
    notifyListeners();
  }

  Future<void> _deliver(ChatMessage temp) async {
    try {
      final local = temp.attachments.isEmpty
          ? null
          : temp.attachments.first.local;
      final sent = await _repo.send(
        conversationId,
        temp.body ?? '',
        replyToId: temp.replyToId,
        file: local,
      );
      if (local != null && sent.attachments.isNotEmpty) {
        final att = sent.attachments.first;
        await FileCache.saveLocal(local, 'c${att.id}', att.name);
      }
      final i = messages.indexOf(temp);
      final exists = messages.any((m) => m.id == sent.id);
      final list = List<ChatMessage>.of(messages);
      if (i >= 0) {
        if (exists) {
          list.removeAt(i);
        } else {
          list[i] = sent;
        }
      }
      messages = list;
      temp.queued = false;
    } on ApiException catch (e) {
      temp.state = SendState.failed;
      // Tidak ada koneksi: pesan teks masuk antrean dan dikirim otomatis nanti.
      if (e.status == null && temp.attachments.isEmpty) temp.queued = true;
    }
    if (temp.queued || messages.contains(temp) == false) await _saveOutbox();
    notifyListeners();
  }

  // ---- menghapus ----
  /// Hapus pesan milikmu. Mengembalikan false bila server menolak (pesan dikembalikan).
  Future<bool> delete(ChatMessage m) async {
    if (m.isPending || m.senderId != myId) return false;
    final index = messages.indexOf(m);
    if (index < 0) return false;
    messages = List.of(messages)..removeAt(index);
    notifyListeners();
    try {
      await _repo.deleteMessage(m.id);
      return true;
    } on ApiException {
      final list = List<ChatMessage>.of(messages);
      list.insert(index.clamp(0, list.length).toInt(), m);
      messages = list;
      notifyListeners();
      return false;
    }
  }

  Future<void> refreshInfo() async {
    try {
      info = await _repo.conversation(conversationId);
      notifyListeners();
    } on ApiException {
      // abaikan; info lama tetap tampil
    }
  }
}
