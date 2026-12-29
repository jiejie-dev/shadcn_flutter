// Compile as a downstream app: never import a private source file here.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:shadcn_flutter/shadcn_flutter_experimental.dart' as preview;
import 'package:shadcn_flutter/shadcn_flutter_extension.dart';

String _label(CheckboxState state) => switch (state) {
  CheckboxState.checked => 'yes',
  CheckboxState.unchecked => 'no',
  CheckboxState.indeterminate => 'mixed',
};

void main() {
  test(
    'public barrels preserve reexports, enums and legacy constructors',
    () async {
      expect(await XFile.fromData(Uint8List(1), name: 'file').length(), 1);
      expect(const Gap(8).mainAxisExtent, 8);
      expect(_label(CheckboxState.indeterminate), 'mixed');
      expect(const SubmissionResult({}, {}).cancelled, isFalse);
      expect(
        const preview.ShadcnPreview(name: 'entry'),
        isA<preview.ShadcnPreview>(),
      );
    },
  );
  testWidgets(
    'app uses typed fields, theme extensions and optional callbacks',
    (t) async {
      const key = FormKey<SliderValue>('slider');
      final c = FormController();
      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: c,
            child: Builder(
              builder: (context) {
                final ThemeData theme = context.theme;
                return Column(
                  children: [
                    FormEntry<SliderValue>(
                      key: key,
                      validator: ValidatorBuilder<SliderValue>((v) => null),
                      child: Slider(
                        value: const SliderValue.single(3),
                        min: 1,
                        max: 5,
                        onChanged: (_) {},
                      ),
                    ),
                    PrimaryButton(
                      onPressed: () {},
                      child: Text('submit', style: theme.typography.base),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      final SubmissionResult result = await t
          .element(find.text('submit'))
          .submitForm();
      expect(result.values[key], const SliderValue.single(3));
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}
