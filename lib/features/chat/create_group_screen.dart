import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'group_widgets.dart';

/// Buat grup: nama, deskripsi (opsional), dan anggota awal. Menutup layar dengan id percakapan sebagai hasil.
class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  static const maxMembers = 100;

  late final ChatRepository _repo;
  late final int _myId;
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final Map<int, ChatUser> _picked = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _myId = context.read<AuthController>().user!.id;
    _repo = ChatRepository(context.read<ApiClient>(), _myId);
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _toggle(ChatUser u) {
    setState(() {
      if (_picked.containsKey(u.id)) {
        _picked.remove(u.id);
      } else if (_picked.length < maxMembers - 1) {
        _picked[u.id] = u;
      }
    });
  }

  Future<void> _create() async {
    final t = _title.text.trim();
    if (t.isEmpty) {
      setState(() => _error = 'Nama grup wajib diisi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final c = await _repo.createGroup(t, _desc.text.trim(), _picked.keys.toList());
      if (mounted) context.pop(c.id);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Grup baru', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          TextField(
            controller: _title,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nama grup'),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _desc,
            maxLength: 300,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
          ),
          const SizedBox(height: 14),
          Text('Anggota (${_picked.length + 1}/$maxMembers)', style: AppTheme.heading(16)),
          const SizedBox(height: 4),
          const Text('Kamu otomatis menjadi pembuat grup. Anggota lain bisa ditambah nanti.',
              style: TextStyle(color: AppColors.gray, fontSize: 13)),
          if (_picked.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final u in _picked.values)
                  InputChip(label: Text(u.name), onDeleted: _busy ? null : () => _toggle(u)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          UserSearchPicker(repo: _repo, selected: _picked, onToggle: _toggle, excludeIds: {_myId}),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.red)),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _busy ? null : _create,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Text('Buat grup'),
          ),
        ],
      ),
    );
  }
}
