import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/appearance.dart';

void main() {
  test('na początku motyw zależy od systemu', () {
    const appearance = Appearance();
    expect(appearance.followsSystem, isTrue);
    expect(appearance.styleFor(systemIsDark: false), AppStyle.light);
    expect(appearance.styleFor(systemIsDark: true), AppStyle.black);
  });

  test('wybrany motyw nie zależy od systemu i daje się wyłączyć', () {
    final sand = const Appearance().withStyle(AppStyle.sand);
    expect(sand.styleFor(systemIsDark: true), AppStyle.sand);
    expect(sand.withStyle(null), const Appearance());
  });

  test('zmiana jednego wyboru nie rusza pozostałych', () {
    final appearance = const Appearance()
        .withStyle(AppStyle.graphite)
        .withActions(AccentColor.green)
        .withTimer(AccentColor.pink);
    expect(
      appearance,
      const Appearance(
        style: AppStyle.graphite,
        actions: AccentColor.green,
        timer: AccentColor.pink,
      ),
    );
    expect(appearance, isNot(const Appearance()));
  });
}
