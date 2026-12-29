import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../screens/contact_support_screen.dart';
import '../screens/legal_screen.dart';

/// Global footer displayed on every page with the required link:
/// "If you have a problem, contact us."
class GlobalSupportFooter extends StatelessWidget {
  const GlobalSupportFooter({
    super.key,
    this.showLegalLink = true,
  });

  final bool showLegalLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.72),
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.outlineVariant,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              icon: const Icon(Icons.support_agent_outlined, size: 18),
              label: const Text(
                SupportConfig.supportLinkText,
                style: TextStyle(decoration: TextDecoration.underline),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ContactSupportScreen(),
                ),
              ),
            ),
            if (showLegalLink)
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LegalScreen(),
                  ),
                ),
                child: const Text('Terms & Privacy'),
              ),
          ],
        ),
      ),
    );
  }
}
