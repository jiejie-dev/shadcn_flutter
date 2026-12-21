import 'package:docs/pages/docs_page.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'alignment_preview.dart';

class AlignmentPage extends StatelessWidget {
  const AlignmentPage({super.key});

  @override
  Widget build(BuildContext context) => DocsPage(
        name: 'alignment',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('文字排版与对齐').h1(),
          const Text('对照同一行文字在不同控件中的位置。试着输入、清空或展开选项，观察文字和图标是否移动。').muted(),
          const AlignmentPreview(),
        ]).gap(16),
      );
}
