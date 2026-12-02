import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import 'portfolio_models.dart';
import 'portfolio_repository.dart';

class PortfolioController extends ChangeNotifier {
  PortfolioController(this._repo);

  final PortfolioRepository _repo;

  bool loading = true;
  String? error;
  List<PortfolioItem> mine = [];
  List<PortfolioItem> recs = [];
  List<BadgeInfo> badges = [];
  bool _disposed = false;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final r = await Future.wait([_repo.mine(), _repo.recommendations(), _repo.badges()]);
      mine = r[0] as List<PortfolioItem>;
      recs = r[1] as List<PortfolioItem>;
      badges = r[2] as List<BadgeInfo>;
      error = null;
    } catch (_) {
      if (mine.isEmpty && recs.isEmpty) error = 'Tidak bisa memuat portofolio. Periksa koneksi lalu coba lagi.';
    }
    loading = false;
    notifyListeners();
  }

  /// Mengembalikan pesan galat, atau null bila berhasil.
  Future<String?> _run(Future<void> Function() act) async {
    try {
      await act();
      await load(silent: true);
      return null;
    } catch (_) {
      return 'Gagal menyimpan perubahan. Coba lagi.';
    }
  }

  Future<String?> add(PortfolioItem i) => _run(() => _repo.add(i));
  Future<String?> remove(PortfolioItem i) => _run(() => _repo.remove(i.entryId!));

  Future<String?> setPublic(PortfolioItem i, bool v) async {
    final old = i.isPublic;
    i.isPublic = v;
    notifyListeners();
    try {
      await _repo.setPublic(i.entryId!, v);
      return null;
    } catch (_) {
      i.isPublic = old;
      notifyListeners();
      return 'Gagal mengubah pengaturan tampil.';
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class PortfolioScreen extends StatelessWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => PortfolioController(PortfolioRepository(c.read<ApiClient>()))..load(),
      child: const _View(),
    );
  }
}

IconData _icon(String source) => switch (source) {
      'badge' => Icons.emoji_events_rounded,
      'certificate' => Icons.workspace_premium_rounded,
      _ => Icons.folder_special_rounded,
    };

Color _color(String source) => switch (source) {
      'badge' => const Color(0xFFF59E0B),
      'certificate' => const Color(0xFF8B5CF6),
      _ => AppColors.blue,
    };

class _View extends StatelessWidget {
  const _View();

  void _toast(BuildContext context, String? msg) {
    if (msg == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PortfolioController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Portfolio & Sertifikat')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => c.load(silent: true),
          child: c.loading
              ? ListView(children: const [SizedBox(height: 120), Center(child: CircularProgressIndicator())])
              : c.error != null
                  ? ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 60),
                        Text(c.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray)),
                        const SizedBox(height: 16),
                        Center(child: OutlinedButton(onPressed: () => c.load(), child: const Text('Coba lagi'))),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        if (c.badges.isNotEmpty) ...[
                          Text('Badge saya', style: AppTheme.heading(18)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final b in c.badges)
                                Chip(
                                  avatar: const Icon(Icons.emoji_events_rounded, size: 18, color: Color(0xFFF59E0B)),
                                  label: Text(b.title),
                                ),
                            ],
                          ),
                          const SizedBox(height: 24),
                        ],
                        Text('Portofolio saya', style: AppTheme.heading(18)),
                        const SizedBox(height: 4),
                        const Text(
                          'Hanya item yang kamu pilih yang masuk di sini. Pilih "Tampil publik" kalau ingin orang lain bisa melihatnya.',
                          style: TextStyle(color: AppColors.gray, height: 1.4),
                        ),
                        const SizedBox(height: 12),
                        if (c.mine.isEmpty)
                          const _Empty('Portofolio masih kosong. Tambahkan dari rekomendasi di bawah.')
                        else
                          for (final i in c.mine)
                            _Card(
                              item: i,
                              trailing: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('Publik', style: TextStyle(fontSize: 12, color: AppColors.gray)),
                                      Switch(
                                        value: i.isPublic,
                                        onChanged: (v) async => _toast(context, await c.setPublic(i, v)),
                                      ),
                                    ],
                                  ),
                                  TextButton(
                                    onPressed: () async => _toast(context, await c.remove(i)),
                                    child: const Text('Keluarkan', style: TextStyle(color: AppColors.red)),
                                  ),
                                ],
                              ),
                            ),
                        const SizedBox(height: 24),
                        Text('Rekomendasi untukmu', style: AppTheme.heading(18)),
                        const SizedBox(height: 4),
                        const Text(
                          'Pencapaianmu yang layak dipamerkan. Tidak ada yang masuk otomatis, kamu yang memilih.',
                          style: TextStyle(color: AppColors.gray, height: 1.4),
                        ),
                        const SizedBox(height: 12),
                        if (c.recs.isEmpty)
                          const _Empty('Belum ada rekomendasi. Selesaikan materi untuk mendapat badge baru.')
                        else
                          for (final i in c.recs)
                            _Card(
                              item: i,
                              trailing: FilledButton.tonal(
                                onPressed: () async => _toast(context, await c.add(i)),
                                child: const Text('Tambah'),
                              ),
                            ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item, required this.trailing});

  final PortfolioItem item;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final color = _color(item.source);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
            child: Icon(_icon(item.source), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  [item.sourceLabel, if ((item.subtitle ?? '').isNotEmpty) item.subtitle!, if (item.date != null) item.date!].join('  ·  '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.gray, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: Text(text, style: const TextStyle(color: AppColors.gray, height: 1.45)),
      );
}
