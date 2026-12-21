/// Tworzy `sw.js`, czyli service worker wersji w przeglądarce.
///
/// Uruchamia się po zbudowaniu aplikacji:
///
///     flutter build web --no-web-resources-cdn --web-content-hash
///     dart run tool/service_worker.dart build/web
///
/// Service worker trzyma pliki aplikacji w pamięci przeglądarki, więc Planer
/// dodany do ekranu początkowego otwiera się także bez internetu, np.
/// w piwnicy siłowni. Lista plików i numer wersji zależą od budowania,
/// dlatego plik powstaje tutaj, a nie leży gotowy w katalogu `web/`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

void main(List<String> arguments) {
  if (arguments.length != 1) {
    stderr.writeln('Użycie: dart run tool/service_worker.dart build/web');
    exitCode = 64;
    return;
  }
  final root = Directory(arguments.single);
  final files = {
    for (final file in root.listSync(recursive: true).whereType<File>())
      _relativePath(root, file): file.readAsBytesSync(),
  };
  final worker = ServiceWorker.fromFiles(files);
  File('${root.path}/sw.js').writeAsStringSync(worker.render());
  final size = worker.precached.fold(
    0,
    (sum, path) => sum + files[path]!.length,
  );
  stdout.writeln(
    'sw.js: wersja ${worker.version}, ${worker.precached.length} plików '
    'na start (${(size / 1048576).toStringAsFixed(1)} MB).',
  );
}

String _relativePath(Directory root, File file) => file.path
    .substring(root.path.length)
    .replaceAll(r'\', '/')
    .replaceFirst(RegExp('^/'), '');

/// Wersja aplikacji i pliki, które przeglądarka pobiera z góry.
class ServiceWorker {
  const ServiceWorker({required this.version, required this.precached});

  /// [files]: ścieżka względem katalogu `build/web` i zawartość pliku.
  ///
  /// Wersja to skrót wszystkich plików, więc każda zmiana w aplikacji daje
  /// nowy `sw.js`. Przeglądarka porównuje go przy każdym otwarciu i wtedy
  /// pobiera nową wersję w tle.
  factory ServiceWorker.fromFiles(Map<String, List<int>> files) {
    final paths = files.keys.where((path) => path != fileName).toList()..sort();
    final summary = StringBuffer();
    for (final path in paths) {
      summary.writeln('$path ${sha256.convert(files[path]!)}');
    }
    return ServiceWorker(
      version: sha256
          .convert(utf8.encode(summary.toString()))
          .toString()
          .substring(0, 12),
      precached: [
        for (final path in paths)
          if (isPrecached(path)) path,
      ],
    );
  }

  static const fileName = 'sw.js';

  final String version;
  final List<String> precached;

  /// Czy plik trzeba mieć, zanim zabraknie internetu.
  ///
  /// Pomija pliki do szukania błędów, licencje (otwierane rzadko), stary
  /// service worker Fluttera i warianty silnika, których wersja w JavaScript
  /// nie wczytuje. Safari, a więc iPhone, używa `canvaskit/canvaskit.*`.
  /// Chrome wczytuje `canvaskit/chromium/`; ten trafia do pamięci przy
  /// pierwszym użyciu, bez pobierania z góry na każdym telefonie.
  static bool isPrecached(String path) {
    const skipped = {
      fileName,
      'flutter_service_worker.js',
      'flutter.js',
      'precache_manifest.json',
      'version.json',
      '.last_build_id',
    };
    if (skipped.contains(path)) return false;
    if (path.endsWith('.map') || path.endsWith('.symbols')) return false;
    if (path.startsWith('assets/NOTICES')) return false;
    if (path.startsWith('canvaskit/')) {
      return path == 'canvaskit/canvaskit.js' ||
          path == 'canvaskit/canvaskit.wasm';
    }
    return true;
  }

  String render() => _template
      .replaceAll('__VERSION__', version)
      .replaceAll(
        '__FILES__',
        const JsonEncoder.withIndent('  ').convert(precached),
      );
}

const _template = r'''
// Plik tworzy tool/service_worker.dart przy budowaniu. Nie zmieniaj ręcznie.
//
// Pliki aplikacji leżą w pamięci przeglądarki, więc Planer otwiera się bez
// internetu. Nowa wersja pobiera się w tle i działa od następnego otwarcia.
'use strict';

const VERSION = '__VERSION__';
const CACHE = 'planer-' + VERSION;
const PRECACHE = __FILES__;

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      // „reload”: z serwera, nie z pamięci podręcznej przeglądarki, żeby
      // index.html i pliki pochodziły z tej samej wersji.
      .then((cache) =>
        cache.addAll(PRECACHE.map((url) => new Request(url, { cache: 'reload' }))),
      )
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      // Zostaje bieżąca wersja i jedna poprzednia: karta otwarta jeszcze
      // na starej wersji może bez internetu doczytać swoje pliki.
      const old = (await caches.keys()).filter(
        (name) => name.startsWith('planer-') && name !== CACHE,
      );
      await Promise.all(old.slice(0, -1).map((name) => caches.delete(name)));
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  if (new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(respond(event));
});

async function respond(event) {
  const request = event.request;
  const cache = await caches.open(CACHE);
  // Każde otwarcie aplikacji dostaje index.html bieżącej wersji.
  if (request.mode === 'navigate') {
    const page = await cache.match('index.html');
    if (page) return page;
  }
  const cached = await cache.match(request);
  if (cached) return cached;
  let response;
  try {
    response = await fetch(request);
  } catch (error) {
    // Bez internetu: może plik jest jeszcze w poprzedniej wersji.
    const older = await caches.match(request);
    if (older) return older;
    throw error;
  }
  if (response.status === 200) {
    // Pliki spoza listy, np. silnik dla Chrome, zostają na następny raz.
    // Zapis idzie w tle, a strona dostaje plik od razu.
    event.waitUntil(cache.put(request, response.clone()).catch(() => {}));
    return response;
  }
  // Starej wersji pliku nie ma już na serwerze, ale może jest w pamięci.
  return (await caches.match(request)) || response;
}
''';
