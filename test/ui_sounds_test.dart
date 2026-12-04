import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/ui/flow_design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('interface sounds play once per gesture and stay off when disabled', () async {
    final played = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('elementary/ui_sound'), (
          call,
        ) async {
          played.add((call.arguments as Map)['name']);
          return null;
        });
    addTearDown(() => FlowSounds.enabled = true);

    FlowHaptics.select(FlowSound.select);
    FlowHaptics.select(FlowSound.select); // the same gesture firing twice
    FlowHaptics.success();
    FlowHaptics.error(sound: false);
    FlowHaptics.tick();
    FlowSounds.enabled = false;
    FlowHaptics.select(FlowSound.shimmer);
    await Future<void>.delayed(Duration.zero);

    expect(played, ['select', 'correct']);
  });
}
