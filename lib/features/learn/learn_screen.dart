import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import '../home/models.dart';
import 'learn_controller.dart';
import 'learn_models.dart';
import 'learn_repository.dart';
import 'learn_style.dart';

/// Tab "Class": daftar bidang + progres + aktivitas belajar terakhir (sesuai desain).
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => LearnController(LearnRepository(c.read<ApiClient>()), c.read<AppRefresh>())..load(),
      child: const _LearnView(),
    );
  }
}

class _LearnView extends StatelessWidget {
  const _LearnView();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<LearnController>();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => c.load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Text('Class & Roadmap', style: AppTheme.heading(26)),
            const SizedBox(height: 18),
            if (c.loading)
              const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))
            else if (c.error != null)
              _ErrorState(message: c.error!, onRetry: () => c.load())
            else ...[
              _SearchBar(c: c),
              const SizedBox(height: 14),
              _Chips(c: c),
              const SizedBox(height: 16),
              if (c.visible.isEmpty)
                const _Empty()
              else
                for (final f in c.visible) _FieldCard(field: f, progress: c.progress[f.id]),
              const SizedBox(height: 14),
              _Activities(items: c.activities),
            ],
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.c});

  final LearnController c;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: c.setQuery,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari kelas atau roadmap...',
        hintStyle: const TextStyle(color: AppColors.muted),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.gray),
        suffixIcon: IconButton(
          tooltip: 'Hanya bidangku',
          onPressed: c.toggleOnlyMine,
          icon: Icon(
            Icons.filter_list_rounded,
            color: c.onlyMine ? AppColors.blue : AppColors.gray,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.line)),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.blue, width: 1.6)),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.c});

  final LearnController c;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: c.chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final label = c.chips[i];
          final active = label == c.chip;
          return GestureDetector(
            onTap: () => c.setChip(label),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: active ? AppColors.blue : Colors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: active ? AppColors.blue : AppColors.line),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : AppColors.gray,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FieldCard extends StatelessWidget {
  const _FieldCard({required this.field, required this.progress});

  final FieldInfo field;
  final FieldProgress? progress;

  Future<void> _select(BuildContext context) async {
    final ok = await context.read<LearnController>().setSelected(field, true);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Gagal memilih bidang. Coba lagi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = fieldColor(field.icon);
    final pct = field.selected ? (progress?.percentage ?? 0) : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push('/class/fields/${field.id}'),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                FieldIconBox(icon: field.icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(field.name, style: AppTheme.heading(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text('${field.materialsCount} materi  ·  ${field.roadmapsCount} roadmap',
                          style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                      const SizedBox(height: 10),
                      ProgressTrack(percent: pct.toDouble(), color: color, height: 7),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                if (field.selected)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${pct.round()}%', style: AppTheme.heading(18, color: color)),
                      const SizedBox(height: 2),
                      const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.check_rounded, size: 14, color: AppColors.green),
                        SizedBox(width: 3),
                        Text('Dipilih', style: TextStyle(color: AppColors.gray, fontSize: 12)),
                      ]),
                    ],
                  )
                else
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.blue, width: 1.4),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: () => _select(context),
                    child: const Text('+ Pilih', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Activities extends StatelessWidget {
  const _Activities({required this.items});

  final List<ActivityItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Aktivitas Belajar', style: AppTheme.heading(18))),
            TextButton(
              onPressed: () => context.push('/class/history'),
              child: const Text('Lihat Semua', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.line),
            ),
            child: const Text('Belum ada aktivitas. Tandai materi selesai untuk mulai mencatat.',
                style: TextStyle(color: AppColors.gray, height: 1.4)),
          )
        else
          ActivityTile(item: items.first),
      ],
    );
  }
}

class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.item});

  final ActivityItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(color: Color(0xFFD1FAE5), shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: AppColors.green, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                const SizedBox(height: 2),
                Text(item.materialTitle ?? '-',
                    style: AppTheme.heading(16), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (item.fieldName != null) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.pale, borderRadius: BorderRadius.circular(20)),
              child: Text(item.fieldShort,
                  style: const TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('Tidak ada bidang yang cocok.', style: TextStyle(color: AppColors.gray))),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
