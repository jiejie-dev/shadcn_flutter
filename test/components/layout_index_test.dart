import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  testWidgets(
    'prefix offsets rebuild when fractional row and column extents change',
    (t) async {
      for (final scale in [1.0, 1.5, 0.75]) {
        const rows = 24, cols = 10;
        double width(int i) => (15.25 + i) * scale;
        double height(int i) => (4.5 + i) * scale;
        await t.pumpWidget(
          ShadcnApp(
            home: Center(
              child: Table(
                columnWidths: {
                  for (int i = 0; i < cols; i++) i: FixedTableSize(width(i)),
                },
                rowHeights: {
                  for (int i = 0; i < rows; i++) i: FixedTableSize(height(i)),
                },
                rows: List.generate(
                  rows,
                  (_) => TableRow(
                    cells: List.generate(
                      cols,
                      (_) => const TableCell(child: SizedBox()),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final layout = t.renderObject<RenderTableLayout>(
          find.byType(RawTableLayout),
        );
        double y = 0;
        for (int row = 0; row < rows; row++) {
          double x = 0;
          for (int col = 0; col < cols; col++) {
            expect(layout.getOffset(col, row), Offset(x, y));
            x += width(col);
          }
          y += height(row);
        }
        expect(layout.getOffset(cols, rows).dy, y);
      }
    },
  );
  testWidgets(
    'custom flex uses topmost paint order then restores natural hit testing',
    (t) async {
      int selected = -1;
      for (final custom in [true, false]) {
        await t.pumpWidget(
          ShadcnApp(
            home: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < 2; i++)
                    PaintOrder(
                      paintOrder: custom ? 1 - i : null,
                      child: Transform.translate(
                        offset: Offset(i == 0 ? 25 : -25, 0),
                        child: GestureDetector(
                          onTap: () => selected = i,
                          behavior: HitTestBehavior.opaque,
                          child: const SizedBox.square(dimension: 50),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        await t.tapAt(t.getCenter(find.byType(Row).last));
        expect(selected, custom ? 0 : 1);
      }
    },
  );
}
