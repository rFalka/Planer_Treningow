@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/service_worker.dart';

void main() {
  Map<String, List<int>> build({String main = 'a'}) => {
    'index.html': [1],
    'flutter_bootstrap.js': [2],
    'main.dart.$main.js': [3],
    'assets/fonts/Inter.1.ttf': [4],
    'assets/NOTICES.2': [5],
    'canvaskit/canvaskit.js': [6],
    'canvaskit/canvaskit.wasm': [7],
    'canvaskit/chromium/canvaskit.wasm': [8],
    'canvaskit/skwasm.wasm': [9],
    'canvaskit/canvaskit.js.symbols': [10],
    'flutter_service_worker.js': [11],
    'flutter.js.map': [12],
    'icons/Icon-192.png': [13],
  };

  test('z góry pobiera aplikację i silnik dla Safari', () {
    expect(ServiceWorker.fromFiles(build()).precached, [
      'assets/fonts/Inter.1.ttf',
      'canvaskit/canvaskit.js',
      'canvaskit/canvaskit.wasm',
      'flutter_bootstrap.js',
      'icons/Icon-192.png',
      'index.html',
      'main.dart.a.js',
    ]);
  });

  test('pomija licencje, mapy, stary service worker i inne silniki', () {
    for (final path in [
      'assets/NOTICES.2',
      'canvaskit/chromium/canvaskit.wasm',
      'canvaskit/skwasm.wasm',
      'canvaskit/canvaskit.js.symbols',
      'flutter_service_worker.js',
      'flutter.js.map',
      'sw.js',
    ]) {
      expect(ServiceWorker.isPrecached(path), isFalse, reason: path);
    }
  });

  test('wersja zmienia się z każdą zmianą pliku, także spoza listy', () {
    final first = ServiceWorker.fromFiles(build()).version;
    expect(ServiceWorker.fromFiles(build()).version, first);
    expect(ServiceWorker.fromFiles(build(main: 'b')).version, isNot(first));
    final notices = build()..['assets/NOTICES.2'] = [99];
    expect(ServiceWorker.fromFiles(notices).version, isNot(first));
  });

  test('poprzedni sw.js nie wpływa na wersję', () {
    final first = ServiceWorker.fromFiles(build()).version;
    final rebuilt = build()..['sw.js'] = [1, 2, 3];
    expect(ServiceWorker.fromFiles(rebuilt).version, first);
  });

  test('plik zawiera wersję i listę plików', () {
    final worker = ServiceWorker.fromFiles(build());
    final script = worker.render();
    expect(script, contains("const VERSION = '${worker.version}';"));
    expect(script, contains('"canvaskit/canvaskit.wasm"'));
    expect(script, isNot(contains('__')));
  });
}
