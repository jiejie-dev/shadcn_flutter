import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class _Text extends TextEditingController {
  bool get listening => hasListeners;
}

class _Date extends DatePickerController {
  _Date() : super(DateTime(2026, 1, 1));
  bool get listening => hasListeners;
}

class _Switch extends SwitchController {
  _Switch(super.value);
  bool get listening => hasListeners;
}

void main() {
  testWidgets(
    'controlled inputs track replacements and release all subscriptions',
    (t) async {
      final a = _Switch(false), b = _Switch(true);
      final oldDate = _Date(), nextDate = _Date();
      final oldText = _Text(), nextText = _Text();
      Widget build(_Switch s, _Date date, _Text text) => ShadcnApp(
        home: Column(
          children: [
            ControlledSwitch(controller: s),
            DateInput(controller: date),
            PhoneInput(controller: text),
          ],
        ),
      );
      await t.pumpWidget(build(a, oldDate, oldText));
      await t.pumpAndSettle();
      await t.pumpWidget(build(b, nextDate, nextText));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect([
        a.listening,
        oldDate.listening,
        oldText.listening,
      ], everyElement(isFalse));
      expect([
        b.listening,
        nextDate.listening,
        nextText.listening,
      ], everyElement(isTrue));
      await t.pumpWidget(const SizedBox());
      expect([
        b.listening,
        nextDate.listening,
        nextText.listening,
      ], everyElement(isFalse));
      for (final item in [a, b, oldDate, nextDate, oldText, nextText]) {
        item.addListener(() {});
        item.dispose();
      }
    },
  );

  testWidgets('toast teardown cancels timers and clears retained handles', (
    t,
  ) async {
    await t.pumpWidget(const ShadcnApp(home: Text('page')));
    final toast = showToast(
      context: t.element(find.text('page')),
      showDuration: const Duration(hours: 1),
      builder: (_, _) => const Text('message'),
    );
    await t.pumpAndSettle();
    expect(toast.isShowing, isTrue);
    await t.pumpWidget(const SizedBox());
    expect(toast.isShowing, isFalse);
    toast.close();
  });
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets(
      'select removal during open overlay never refocuses a disposed node $platform',
      (t) async {
        await t.pumpWidget(
          ShadcnApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              child: Center(
                child: Select<int>(
                  value: 1,
                  onChanged: (_) {},
                  itemBuilder: (_, _) => const Text('one'),
                  popup: (_) => const Text('popup'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('one'));
        await t.pumpAndSettle();
        expect(find.text('popup'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Command rebinds and never disposes a caller controller', (
    t,
  ) async {
    final a = _Text()..text = 'first';
    final b = _Text()..text = 'second';
    final queries = <String?>[];
    Widget build(TextEditingController? c) => ShadcnApp(
      home: Command(
        controller: c,
        debounceDuration: Duration.zero,
        builder: (_, query) async* {
          queries.add(query);
          yield [];
        },
      ),
    );
    for (final c in [a, b, null]) {
      await t.pumpWidget(build(c));
      await t.pumpAndSettle();
    }
    expect(queries, containsAllInOrder(['first', 'second']));
    await t.pumpWidget(const SizedBox());
    for (final c in [a, b]) {
      expect(c.listening, isFalse);
      c.addListener(() {});
      c.dispose();
    }
  });
  testWidgets(
    'TextField handles feature removal, controller and focus replacement',
    (t) async {
      final a = _Text(), b = _Text();
      final focus = FocusNode(), states = WidgetStatesController();
      Widget build(_Text c, bool external, bool features) => ShadcnApp(
        home: TextField(
          controller: c,
          focusNode: external ? focus : null,
          statesController: external ? states : null,
          features: features
              ? const [
                  InputFeature.clear(
                    visibility: InputFeatureVisibility.focused,
                  ),
                  InputFeature.clear(
                    visibility: InputFeatureVisibility.hovered,
                  ),
                  InputFeature.clear(),
                ]
              : const [],
        ),
      );
      await t.pumpWidget(build(a, true, true));
      await t.pumpWidget(build(b, false, true));
      expect(a.listening, isFalse);
      focus.requestFocus();
      states.update(WidgetState.hovered, true);
      await t.pumpWidget(build(b, true, false));
      await t.pumpWidget(const SizedBox());
      expect(b.listening, isFalse);
      for (final c in [a, b, states, focus]) {
        c.addListener(() {});
        c.dispose();
      }
    },
  );
  testWidgets('OTP shrink detaches old focus nodes and values', (t) async {
    final c = FormController();
    const k = FormKey<OTPCodepointList>('otp');
    Widget build(int n) => ShadcnApp(
      home: Form(
        controller: c,
        child: FormEntry<OTPCodepointList>(
          key: k,
          child: InputOTP(
            initialValue: const [49, 50, 51],
            children: List.filled(n, const CharacterInputOTPChild()),
          ),
        ),
      ),
    );
    for (final n in [3, 1, 2]) {
      await t.pumpWidget(build(n));
      expect(c.getValue(k), [49, 50, 51].take(n));
    }
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
