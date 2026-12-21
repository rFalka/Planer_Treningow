/// Funkcje przeglądarki, z których korzysta wersja na iPhone'a.
///
/// Plik dobiera się do platformy: w przeglądarce działa `browser_web.dart`,
/// a na Androidzie i Windows `browser_none.dart`, w którym nic się nie dzieje.
/// Dzięki temu reszta aplikacji nie importuje bibliotek przeglądarki.
library;

export 'browser_none.dart' if (dart.library.js_interop) 'browser_web.dart';
