import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import 'learn_models.dart';
import 'learn_repository.dart';
import 'learn_style.dart';

/// Detail satu bidang: deskripsi, tombol pilih/hapus, dan daftar roadmap-nya.
class FieldScreen extends StatefulWidget {
  const FieldScreen({super.key, required this.fieldId});

  final int fieldId;

  @override
  State<FieldScreen> createState() => _FieldScreenState();
}

class _FieldScreenState extends State<FieldScreen> {
  late final LearnRepository _repo;
  late final AppRefresh _refresh;
  FieldInfo? _field;
  List<RoadmapSummary> _roadmaps = const [];
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _repo = LearnRepository(context.read<ApiClient>());
    _refresh = context.read<AppRefresh>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([_repo.fields(), _repo.roadmaps(widget.fieldId)]);
      final all = results[0] as List<FieldInfo>;
      final found = all.where((f) => f.id == widget.fieldId);
      if (found.isEmpty) {
        _error = 'Bidang tidak ditemukan.';
      } else {
        _field = found.first;
        _roadmaps = results[1] as List<RoadmapSummary>;
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleSelected() async {
    final f = _field!;
    if (f.selected) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Hapus dari bidangku?'),
          content: const Text('Progres belajarmu tetap tersimpan. Kamu bisa memilih bidang ini lagi kapan saja.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _saving = true);
    try {
      if (f.selected) {
        await _repo.removeField(f.id);
        f.selected = false;
      } else {
        await _repo.addField(f.id);
        f.selected = true;
      }
      _refresh.bump();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_field?.name ?? 'Bidang', style: AppTheme.heading(20)),
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, style: const TextStyle(color: AppColors.gray)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                  ]),
                )
              : _body(_field!),
    );
  }

  Widget _body(FieldInfo f) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          Row(
            children: [
              FieldIconBox(icon: f.icon, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.name, style: AppTheme.heading(20)),
                    const SizedBox(height: 4),
                    Text('${f.materialsCount} materi  ·  ${f.roadmapsCount} roadmap  ·  ${f.usersCount} pelajar',
                        style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          if ((f.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(f.description!, style: const TextStyle(color: AppColors.gray, height: 1.45)),
          ],
          const SizedBox(height: 18),
          if (f.selected)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder(),
                foregroundColor: AppColors.gray,
              ),
              onPressed: _saving ? null : _toggleSelected,
              icon: const Icon(Icons.check_rounded, color: AppColors.green),
              label: const Text('Dipilih  ·  ketuk untuk menghapus'),
            )
          else
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _saving ? null : _toggleSelected,
              child: const Text('+ Pilih bidang ini'),
            ),
          const SizedBox(height: 26),
          Text('Roadmap', style: AppTheme.heading(18)),
          const SizedBox(height: 12),
          if (_roadmaps.isEmpty)
            const Text('Belum ada roadmap untuk bidang ini.', style: TextStyle(color: AppColors.gray))
          else
            for (final r in _roadmaps) _RoadmapCard(roadmap: r),
        ],
      ),
    );
  }
}

class _RoadmapCard extends StatelessWidget {
  const _RoadmapCard({required this.roadmap});

  final RoadmapSummary roadmap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => context.push('/class/roadmaps/${roadmap.id}'),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(roadmap.title, style: AppTheme.heading(16)),
                      if ((roadmap.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(roadmap.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.gray, height: 1.35, fontSize: 13)),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: AppColors.pale, borderRadius: BorderRadius.circular(20)),
                            child: Text(difficultyLabel(roadmap.difficulty),
                                style: const TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 10),
                          Text('${roadmap.stepsCount} tahap',
                              style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
