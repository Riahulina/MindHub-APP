import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import 'learn_models.dart';
import 'learn_repository.dart';
import 'learn_style.dart';

/// Detail roadmap: tahap demi tahap, materi per tahap, dan tanda selesai.
class RoadmapScreen extends StatefulWidget {
  const RoadmapScreen({super.key, required this.roadmapId});

  final int roadmapId;

  @override
  State<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends State<RoadmapScreen> {
  late final LearnRepository _repo;
  late final AppRefresh _refresh;
  RoadmapDetail? _rm;
  String? _error;
  bool _loading = true;
  final Set<int> _busy = {};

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
      _rm = await _repo.roadmap(widget.roadmapId);
    } on ApiException catch (e) {
      _error = e.status == 404 ? 'Roadmap tidak ditemukan.' : e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Update langsung di layar, lalu sinkron ke server; dikembalikan bila gagal.
  Future<void> _setStatus(MaterialItem m, String status) async {
    if (_busy.contains(m.id) || m.status == status) return;
    final prev = m.status;
    _busy.add(m.id);
    setState(() => m.status = status);
    try {
      await _repo.setProgress(m.id, status);
      _refresh.bump(); // Home & Class ikut diperbarui
    } on ApiException {
      if (mounted) setState(() => m.status = prev);
      _snack('Gagal menyimpan progres. Coba lagi.');
    } finally {
      _busy.remove(m.id);
    }
  }

  void _toggle(MaterialItem m) => _setStatus(m, m.completed ? 'not_started' : 'completed');

  Future<void> _openLink(MaterialItem m) async {
    final uri = Uri.tryParse(m.externalUrl ?? '');
    var ok = false;
    if (uri != null) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        ok = false;
      }
    }
    if (!ok) {
      _snack('Tidak bisa membuka tautan.');
      return;
    }
    if (m.status == 'not_started') _setStatus(m, 'in_progress');
  }

  Future<void> _showMaterial(MaterialItem m) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => _MaterialSheet(material: m),
    );
    if (action == 'open') {
      await _openLink(m);
    } else if (action == 'complete') {
      _setStatus(m, 'completed');
    } else if (action == 'undo') {
      _setStatus(m, 'not_started');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Roadmap', style: AppTheme.heading(20)),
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
              : _body(_rm!),
    );
  }

  Widget _body(RoadmapDetail rm) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (rm.fieldName != null)
                  Text(rm.fieldName!, style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(rm.title, style: AppTheme.heading(20)),
                if ((rm.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(rm.description!, style: const TextStyle(color: AppColors.gray, height: 1.4)),
                ],
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${rm.percent.round()}%', style: AppTheme.heading(34, color: AppColors.navy)),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${rm.completedMaterials} dari ${rm.totalMaterials} materi selesai',
                          style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressTrack(percent: rm.percent, height: 8),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (rm.steps.isEmpty)
            const Text('Roadmap ini belum punya tahapan.', style: TextStyle(color: AppColors.gray))
          else
            for (final s in rm.steps)
              _StepCard(
                step: s,
                busy: _busy,
                onToggle: _toggle,
                onOpen: _showMaterial,
              ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step, required this.busy, required this.onToggle, required this.onOpen});

  final RoadmapStepItem step;
  final Set<int> busy;
  final void Function(MaterialItem) onToggle;
  final void Function(MaterialItem) onOpen;

  @override
  Widget build(BuildContext context) {
    final done = step.allDone;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: done ? AppColors.green : AppColors.pale,
                    shape: BoxShape.circle,
                  ),
                  child: done
                      ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                      : Text('${step.order}',
                          style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(step.title, style: AppTheme.heading(16)),
                      const SizedBox(height: 2),
                      Text(
                        '${step.doneCount}/${step.materials.length} materi'
                        '${step.estimatedHours != null ? '  ·  ± ${step.estimatedHours} jam' : ''}',
                        style: const TextStyle(color: AppColors.gray, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (step.materials.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Belum ada materi.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ),
            )
          else
            for (final m in step.materials)
              _MaterialRow(material: m, onToggle: () => onToggle(m), onOpen: () => onOpen(m)),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.material, required this.onToggle, required this.onOpen});

  final MaterialItem material;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final m = material;
    final IconData statusIcon = m.completed
        ? Icons.check_circle_rounded
        : m.inProgress
            ? Icons.timelapse_rounded
            : Icons.radio_button_unchecked_rounded;
    final Color statusColor = m.completed
        ? AppColors.green
        : m.inProgress
            ? AppColors.blue
            : AppColors.muted;

    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 16, 2),
        child: Row(
          children: [
            IconButton(
              tooltip: m.completed ? 'Batalkan selesai' : 'Tandai selesai',
              onPressed: onToggle,
              icon: Icon(statusIcon, color: statusColor, size: 28),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: m.completed ? AppColors.gray : AppColors.ink,
                      decoration: m.completed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(contentTypeIcon(m.contentType), size: 14, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text(contentTypeLabel(m.contentType), style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                    if (m.inProgress) ...[
                      const SizedBox(width: 8),
                      const Text('Sedang dipelajari', style: TextStyle(color: AppColors.blue, fontSize: 12)),
                    ],
                  ]),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _MaterialSheet extends StatelessWidget {
  const _MaterialSheet({required this.material});

  final MaterialItem material;

  @override
  Widget build(BuildContext context) {
    final m = material;
    final hasUrl = (m.externalUrl ?? '').isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppColors.pale, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(contentTypeIcon(m.contentType), size: 14, color: AppColors.blue),
                const SizedBox(width: 6),
                Text(contentTypeLabel(m.contentType),
                    style: const TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: 12),
            Text(m.title, style: AppTheme.heading(20)),
            const SizedBox(height: 8),
            Text(
              (m.description ?? '').isNotEmpty ? m.description! : 'Belum ada deskripsi untuk materi ini.',
              style: const TextStyle(color: AppColors.gray, height: 1.45),
            ),
            const SizedBox(height: 20),
            if (hasUrl) ...[
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context, 'open'),
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
                label: const Text('Buka materi'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
                foregroundColor: m.completed ? AppColors.gray : AppColors.green,
                side: BorderSide(color: m.completed ? AppColors.line : AppColors.green),
              ),
              onPressed: () => Navigator.pop(context, m.completed ? 'undo' : 'complete'),
              icon: Icon(m.completed ? Icons.undo_rounded : Icons.check_circle_outline_rounded),
              label: Text(m.completed ? 'Batalkan selesai' : 'Tandai selesai'),
            ),
          ],
        ),
      ),
    );
  }
}
