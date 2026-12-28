import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

void main() {
  testWidgets('相等校验支持字符串并返回本地化错误', (tester) async {
    await tester.pumpWidget(const SimpleApp(child: Text('form')));
    final context = tester.element(find.text('form'));
    const validator = CompareTo<String>.equal('abc');
    final result = await validator.validate(
      context,
      'def',
      FormValidationMode.changed,
    );
    expect(result, isA<InvalidResult>());
    expect((result as InvalidResult).message, contains('abc'));
    expect(
      await validator.validate(context, 'abc', FormValidationMode.changed),
      isNull,
    );
  });

  testWidgets('局部按钮主题覆盖祖先样式且不传给子按钮', (tester) async {
    final calls = <String>{};
    PrimaryButtonTheme style(String name) => PrimaryButtonTheme(
      padding: (context, states, value) {
        calls.add(name);
        return value;
      },
    );
    await tester.pumpWidget(
      SimpleApp(
        child: Center(
          child: ComponentTheme<PrimaryButtonTheme>(
            data: style('ancestor'),
            child: PrimaryButton(
              theme: style('local'),
              onPressed: () {},
              child: PrimaryButton(
                onPressed: () {},
                child: const Text('nested'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(calls, {'ancestor', 'local'});
  });

  test('小数输入保留前导零与精度限制', () {
    final formatter = TextInputFormatters.digitsOnly(decimalDigits: 3);
    var value = TextEditingValue.empty;
    for (final text in ['0', '0.', '0.0', '0.00', '0.007', '0.0078']) {
      value = formatter.formatEditUpdate(value, TextEditingValue(text: text));
    }
    expect(value.text, '0.007');
  });

  testWidgets('输入与清空各通知一次，移动光标和卸载不会触发通知', (tester) async {
    final changes = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      SimpleApp(
        child: TextField(
          controller: controller,
          onChanged: changes.add,
          features: const [InputFeature.clear()],
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'abc');
    controller.selection = const TextSelection.collapsed(offset: 1);
    await tester.pumpAndSettle();
    expect(changes, ['abc']);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(changes, ['abc', '']);
    await tester.pumpWidget(const SizedBox());
    controller.text = 'detached';
    expect(changes, ['abc', '']);
  });

  testWidgets('选择器应用局部装饰，内容可通过原有弹层主动关闭', (tester) async {
    var decorated = false;
    await tester.pumpWidget(
      SimpleApp(
        child: Center(
          child: Select<String>(
            value: 'open',
            onChanged: (_) {},
            itemBuilder: (_, value) => Text(value),
            decoration: (context, states, value) {
              decorated = true;
              return value;
            },
            popup: SelectPopup<String>.builder(
              shrinkWrap: true,
              enableSearch: false,
              builder: (_, query) => SelectItemList(
                children: [
                  Builder(
                    builder: (context) => PrimaryButton(
                      onPressed: () => SelectPopupHandle.of(context).close(),
                      child: const Text('close'),
                    ),
                  ),
                ],
              ),
            ).call,
          ),
        ),
      ),
    );
    expect(decorated, isTrue);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('close'), findsOneWidget);
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(find.text('close'), findsNothing);
  });

  testWidgets('消息回应在双向布局中保留气泡及回应', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        SimpleApp(
          child: Center(
            child: Directionality(
              textDirection: direction,
              child: const ChatReaction(
                reaction: ChatReactionContainer(child: Text('+1')),
                child: SizedBox(width: 120, height: 60, child: Text('hello')),
              ),
            ),
          ),
        ),
      );
      expect(find.text('+1'), findsOneWidget);
      expect(
        tester.getSize(find.byType(ChatReaction)).height,
        greaterThanOrEqualTo(60),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
