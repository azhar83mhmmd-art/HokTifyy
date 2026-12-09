import 'package:flutter/material.dart';

import 'vynora_home_page.dart';

/// Tetap ada agar pemasangan lama (`const HomeFeaturesCard()`) tidak rusak.
/// Isinya kini baris kaca yang membuka halaman "Dynamic Island & Widget".
class HomeFeaturesCard extends StatelessWidget {
  const HomeFeaturesCard({super.key});

  @override
  Widget build(BuildContext context) => const VynoraHomeTile();
}
