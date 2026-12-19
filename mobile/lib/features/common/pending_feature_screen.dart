import 'package:flutter/material.dart';

import '../../shared/widgets/async_view.dart';

/// Rute ke layar 'belum tersedia' dengan nama fitur yang aman untuk URL.
String soonRoute(String feature) => '/soon/${Uri.encodeComponent(feature)}';

/// Layar sementara untuk fitur yang dikerjakan di Tahap 5.
/// Sengaja jujur: tidak berpura-pura berfungsi.
class PendingFeatureScreen extends StatelessWidget {
  const PendingFeatureScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(
        icon: Icons.construction_rounded,
        title: '$title belum tersedia',
        message:
            'Fitur ini sedang dikerjakan dan akan aktif di rilis berikutnya. '
            'Untuk sementara kamu bisa memakainya lewat website.',
      ),
    );
  }
}
