{{flutter_js}}
{{flutter_build_config}}

// Bez serviceWorkerSettings: domyślny service worker Fluttera jest wycofany
// i przy starcie wyrejestrowuje każdy inny, także nasz sw.js.
_flutter.loader.load();
