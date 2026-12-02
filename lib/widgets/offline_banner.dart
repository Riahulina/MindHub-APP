import 'package:flutter/material.dart';

import '../core/offline_cache.dart';

/// Pita kecil di atas layar saat server tidak terjangkau.
/// Susunan widget SELALU sama (pita hanya mengecil jadi nol), supaya layar aplikasi tidak dipindah-pindah.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Net.instance,
      builder: (context, _) {
        final offline = !Net.instance.online;
        return Column(
          children: [
            if (offline)
              Material(
                color: const Color(0xFF334155),
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
                    child: const Text(
                      'Offline - menampilkan data tersimpan',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              )
            else
              const SizedBox.shrink(key: ValueKey('banner-empty')),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: offline,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}
