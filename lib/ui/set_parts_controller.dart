import 'package:flutter/foundation.dart';

import '../domain/technique/technique.dart';
import 'countdown_controller.dart';

/// Przebieg jednej serii klastra albo rest-pause: ćwiczący kończy część
/// dotknięciem, a krótka przerwa rusza sama.
///
/// Trzy ostatnie sekundy przerwy mają sygnał, bo do sztangi trzeba wrócić,
/// zanim zegar dojdzie do zera.
class SetPartsController extends ChangeNotifier {
  SetPartsController(this.technique);

  final PausedTechnique technique;
  int _done = 0;
  bool _isStopped = false;
  CountdownController? _pause;

  /// Liczba zrobionych części.
  int get done => _done;
  int get total => technique.plannedParts.length;

  /// Czy zostało już tylko zapisanie wyniku.
  bool get isFinished => _isStopped || _done >= total;

  /// Trwająca krótka przerwa; `null`, gdy kolej na następną część.
  CountdownController? get pause => switch (_pause) {
    final pause? when !pause.isFinished => pause,
    _ => null,
  };

  void finishPart() {
    if (isFinished) return;
    _done++;
    _clearPause();
    if (!isFinished) {
      _pause = CountdownController(technique.pause, signalsEnding: true)
        ..addListener(notifyListeners)
        ..start();
    }
    notifyListeners();
  }

  void skipPause() {
    _clearPause();
    notifyListeners();
  }

  /// Wraca przed ostatnie dotknięcie: do serii skończonej za wcześnie albo do
  /// poprzedniej części.
  void undo() {
    if (_isStopped) {
      _isStopped = false;
    } else if (_done > 0) {
      _done--;
    }
    _clearPause();
    notifyListeners();
  }

  /// Kończy serię wcześniej albo rezygnuje z zegara.
  void stop() {
    _isStopped = true;
    _clearPause();
    notifyListeners();
  }

  void _clearPause() {
    _pause?.dispose();
    _pause = null;
  }

  @override
  void dispose() {
    _clearPause();
    super.dispose();
  }
}
