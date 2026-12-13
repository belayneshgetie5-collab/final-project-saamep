import 'package:flutter/material.dart';

import 'public_portal.dart';

class PublicPortalShell extends StatelessWidget {
  const PublicPortalShell({
    super.key,
    required this.path,
  });

  final String path;

  @override
  Widget build(BuildContext context) => switch (path) {
        '/about' => const PublicPortalAboutScreen(),
        '/apps' => const PublicPortalAppsScreen(),
        '/overview' => const PublicPortalOverviewScreen(
            initialPage: 'overview',
          ),
        '/contact' => const PublicPortalContactScreen(),
        '/contact-us' => const PublicPortalContactUsScreen(),
        _ => Scaffold(
            body: Center(
              child: Text('Unknown public portal page: $path'),
            ),
          ),
      };
}
