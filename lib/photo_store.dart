import 'dart:io';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

class PhotoStore {
  static Future<Directory> dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/photos');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Copies the captured file into the app photo folder and exports a copy to
  /// Pictures/K-Camera in the phone gallery. Returns the file and whether the
  /// gallery export worked.
  static Future<(File, bool)> save(String srcPath) async {
    final d = await dir();
    final n = DateTime.now();
    String p(int v) => v.toString().padLeft(2, '0');
    final base =
        'KCAM_${n.year}${p(n.month)}${p(n.day)}_${p(n.hour)}${p(n.minute)}${p(n.second)}';
    var f = File('${d.path}/$base.jpg');
    var i = 1;
    while (await f.exists()) {
      f = File('${d.path}/${base}_$i.jpg');
      i++;
    }
    await File(srcPath).copy(f.path);
    var inGallery = false;
    try {
      if (!await Gal.hasAccess(toAlbum: true)) {
        await Gal.requestAccess(toAlbum: true);
      }
      await Gal.putImage(f.path, album: 'K-Camera');
      inGallery = true;
    } catch (_) {}
    try {
      await File(srcPath).delete();
    } catch (_) {}
    return (f, inGallery);
  }

  static Future<List<File>> list() async {
    final d = await dir();
    final files = await d
        .list()
        .where((e) => e is File && e.path.toLowerCase().endsWith('.jpg'))
        .map((e) => e as File)
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  static String formatDate(DateTime d) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    String p(int v) => v.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year}, ${p(d.hour)}:${p(d.minute)}';
  }

  static String formatSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
}
