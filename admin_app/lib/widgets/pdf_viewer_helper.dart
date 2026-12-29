import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared/shared.dart';

import '../data/admin_advertiser_service.dart';

/// Downloads a Proof of Payment PDF from Firestore (handling inline or chunked
/// storage) and opens it via the OS share/PDF viewer sheet.
Future<void> openOrShareProofPdf(
  BuildContext context,
  ProofOfPayment pop,
) async {
  try {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Loading PDF Proof of Payment…')),
    );
    final bytes = await AdminAdvertiserService().downloadProofPdfBytes(pop);
    final dir = await getTemporaryDirectory();
    final safeName = pop.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'Proof of Payment — @${pop.username}',
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open PDF: $e')),
      );
    }
  }
}
