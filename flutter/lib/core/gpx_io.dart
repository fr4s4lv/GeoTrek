import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'store.dart';
import 'track_stats.dart';

String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _-]'), '').trim().replaceAll(' ', '_');

/// Salva il GPX e lo condivide (telefono) o lo mette nella cartella Download (computer).
/// Restituisce un testo da mostrare all'utente.
Future<String> exportGpx(Track t) async {
  final name = '${_safe(t.name).isEmpty ? 'percorso' : _safe(t.name)}.gpx';
  if (Platform.isAndroid || Platform.isIOS) {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}${Platform.pathSeparator}$name');
    await f.writeAsString(t.gpx());
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/gpx+xml')], text: t.name);
    return 'GPX pronto da condividere';
  }
  final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final f = File('${dir.path}${Platform.pathSeparator}$name');
  await f.writeAsString(t.gpx());
  return 'Salvato in ${f.path}';
}

/// Sceglie uno o più file GPX e li aggiunge ai percorsi. Restituisce quanti ne ha letti.
Future<List<Track>> pickGpx() async {
  final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
  final out = <Track>[];
  if (r == null) return out;
  for (final f in r.files) {
    final bytes = f.bytes ?? (f.path == null ? null : await File(f.path!).readAsBytes());
    if (bytes == null) continue;
    final t = parseGpx(utf8.decode(bytes, allowMalformed: true), fallbackName: f.name.replaceAll(RegExp(r'\.gpx$', caseSensitive: false), ''));
    if (t != null) out.add(t);
  }
  return out;
}
