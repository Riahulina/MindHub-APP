import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/file_cache.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import 'chat_models.dart';
import '../home/post_widgets.dart';

/// Avatar lawan bicara: foto bila ada, kalau tidak inisial berwarna.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.name, this.url, this.radius = 28});

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (url == null) return AvatarInitials(name, radius: radius);
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.pale,
      child: ClipOval(
        child: Image.network(
          url!,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => AvatarInitials(name, radius: radius),
        ),
      ),
    );
  }
}

/// Centang pesan milikmu: satu = terkirim, dua biru = sudah dibaca, jam = sedang dikirim.
class ReadTicks extends StatelessWidget {
  const ReadTicks({super.key, required this.read, this.sending = false, this.color});

  final bool read;
  final bool sending;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (sending) return Icon(Icons.schedule_rounded, size: 15, color: color ?? AppColors.muted);
    return Icon(
      read ? Icons.done_all_rounded : Icons.done_rounded,
      size: 17,
      color: read ? AppColors.blue : (color ?? AppColors.muted),
    );
  }
}

/// Lampiran di dalam gelembung. Berkas disimpan di HP; server hanya menitipkan sampai penerima mengunduhnya.
/// Foto diunduh otomatis saat tampil, dokumen diunduh saat diketuk.
class AttachmentView extends StatefulWidget {
  const AttachmentView({super.key, required this.attachment, required this.color, required this.mine});

  final ChatAttachment attachment;
  final Color color;
  final bool mine;

  @override
  State<AttachmentView> createState() => _AttachmentViewState();
}

class _AttachmentViewState extends State<AttachmentView> {
  Future<File?>? _image;
  bool _busy = false;
  bool _gone = false;

  ChatAttachment get a => widget.attachment;
  bool get _remote => a.id > 0 && a.messageId > 0;
  String get _url => '/messages/${a.messageId}/attachments/${a.id}';
  String get _key => 'c${a.id}';

  /// Penerima memberi tahu server bahwa berkas sudah aman di HP, supaya server menghapusnya.
  Future<void> Function()? get _onSaved => widget.mine
      ? null
      : () async {
          await context.read<ApiClient>().dio.post('/messages/${a.messageId}/attachments/${a.id}/received');
        };

  @override
  void initState() {
    super.initState();
    if (a.isImage && _remote) _image = _loadImage();
  }

  Future<File?> _loadImage() async {
    final local = await FileCache.localFile(_key, a.name, persistent: true);
    if (local != null) return local;
    if (!a.available) {
      _gone = true;
      return null;
    }
    try {
      return await FileCache.fetch(context.read<ApiClient>().dio, _url,
          key: _key, name: a.name, persistent: true, onSaved: _onSaved);
    } catch (_) {
      return null;
    }
  }

  Future<void> _open() async {
    if (!_remote || _busy) return;
    final local = await FileCache.localFile(_key, a.name, persistent: true);
    if (local == null && !a.available) {
      setState(() => _gone = true);
      return;
    }
    setState(() => _busy = true);
    final err = await FileCache.open(context.read<ApiClient>().dio, _url,
        key: _key, name: a.name, persistent: true, onSaved: _onSaved);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (err == goneMessage) _gone = true;
    });
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.block_rounded, size: 18, color: widget.color),
          const SizedBox(width: 8),
          Flexible(child: Text('${a.name} · berkas sudah tidak tersedia', style: TextStyle(color: widget.color, fontSize: 13))),
        ]),
      );
    }
    if (a.isImage && _image != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: GestureDetector(
          onTap: _open,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FutureBuilder<File?>(
              future: _image,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.done && snap.data != null) {
                  return Image.file(snap.data!, width: 220, height: 220, fit: BoxFit.cover);
                }
                if (snap.connectionState == ConnectionState.done && _gone) {
                  return Container(
                    width: 220,
                    height: 100,
                    color: const Color(0x22000000),
                    alignment: Alignment.center,
                    child: Text('Foto sudah tidak tersedia', style: TextStyle(color: widget.color, fontSize: 13)),
                  );
                }
                return Container(
                  width: 220,
                  height: 160,
                  color: const Color(0x22000000),
                  alignment: Alignment.center,
                  child: snap.connectionState == ConnectionState.done
                      ? Icon(Icons.broken_image_outlined, color: widget.color)
                      : const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                );
              },
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: _remote ? _open : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _busy
                ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: widget.color))
                : Icon(a.isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined, size: 22, color: widget.color),
            const SizedBox(width: 8),
            Flexible(
              child: Text('${a.name}  ·  ${chatFileSize(a.size)}',
                  style: TextStyle(color: widget.color, fontSize: 13.5, decoration: _remote ? TextDecoration.underline : null)),
            ),
          ],
        ),
      ),
    );
  }
}
