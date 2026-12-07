import 'dart:io';

/// Dossier où l'on range les fichiers JSON.
///
/// Sur Android, `Directory.systemTemp` est un dossier temporaire recréé à
/// chaque lancement (`/data/user/0/<app>/code_cache/<aléatoire>`) : on remonte
/// donc au dossier privé de l'app et on utilise son sous-dossier `files/`,
/// qui, lui, est conservé entre deux lancements.
/// Sur desktop (Windows, Linux, macOS), le dossier temporaire système suffit.
Directory _baseDir() {
  final tmp = Directory.systemTemp.path;
  if (Platform.isAndroid) {
    var i = tmp.indexOf('/code_cache');
    if (i < 0) i = tmp.indexOf('/cache');
    if (i > 0) return Directory('${tmp.substring(0, i)}/files');
  }
  return Directory.systemTemp;
}

File _fileFor(String key) =>
    File('${_baseDir().path}${Platform.pathSeparator}minishop_$key.json');

Future<String?> readValue(String key) async {
  try {
    final f = _fileFor(key);
    return await f.exists() ? await f.readAsString() : null;
  } catch (_) {
    return null;
  }
}

Future<void> writeValue(String key, String value) async {
  try {
    final f = _fileFor(key);
    await f.parent.create(recursive: true);
    await f.writeAsString(value, flush: true);
  } catch (_) {
    // La persistance est un « plus » : une erreur ne doit pas bloquer l'app.
  }
}
