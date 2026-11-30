import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a CSV report to the Android share sheet.
abstract class ReportSharer {
  Future<void> shareCsv({required String fileName, required String csv});
}

/// Writes the CSV (UTF-8 with BOM, so spreadsheet apps read "Rp"/accents
/// right) to the cache directory and opens the share sheet.
class SharePlusReportSharer implements ReportSharer {
  const SharePlusReportSharer();

  @override
  Future<void> shareCsv({required String fileName, required String csv}) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: fileName)],
        subject: fileName,
        title: fileName,
      ),
    );
  }
}

final reportSharerProvider = Provider<ReportSharer>(
  (_) => const SharePlusReportSharer(),
);
