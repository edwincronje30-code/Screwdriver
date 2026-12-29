import 'package:flutter/material.dart';
import 'package:shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/support_footer.dart';

/// Dedicated Terms & Conditions and POPIA Privacy Policy page
/// displaying the full Legal v3 text.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  Future<void> _launchEmail(BuildContext context, String email) async {
    final uri = Uri(scheme: 'mailto', path: email);
    try {
      final launched = await launchUrl(uri);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Contact email: $email')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Contact email: $email')),
        );
      }
    }
  }

  Widget _buildSection(BuildContext context, LegalSection section) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              section.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(section.body, style: theme.textTheme.bodyMedium),
            if (section.linkLabel != null && section.linkEmail != null) ...[
              const SizedBox(height: 8),
              ActionChip(
                avatar: const Icon(Icons.email_outlined, size: 16),
                label: Text(section.linkLabel!),
                onPressed: () => _launchEmail(context, section.linkEmail!),
              ),
            ],
            if (section.links.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: section.links
                    .map(
                      (link) => ActionChip(
                        avatar: const Icon(Icons.email_outlined, size: 16),
                        label: Text(link.label),
                        onPressed: () => _launchEmail(context, link.email),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Terms, Conditions & Legals'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Terms & Conditions'),
              Tab(text: 'Privacy Policy (POPIA)'),
            ],
          ),
        ),
        bottomNavigationBar: const GlobalSupportFooter(showLegalLink: false),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  LegalContent.termsTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Last Updated: ${LegalContent.lastUpdated}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                const Text(LegalContent.termsIntro),
                const SizedBox(height: 16),
                for (final section in LegalContent.termsSections)
                  _buildSection(context, section),
              ],
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  LegalContent.privacyTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Last Updated: ${LegalContent.lastUpdated}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                const Text(LegalContent.privacyIntro),
                const SizedBox(height: 16),
                for (final section in LegalContent.privacySections)
                  _buildSection(context, section),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
