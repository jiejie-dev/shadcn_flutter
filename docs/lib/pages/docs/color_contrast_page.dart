import 'package:docs/pages/docs_page.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'color_comparison.dart';

class ColorContrastPage extends StatelessWidget {
  const ColorContrastPage({super.key});
  @override
  Widget build(BuildContext context) => DocsPage(
      name: 'color-contrast',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('交互色对比').h1(),
        const Text('选择品牌色或输入色值，对比原色与适配后的按钮。试试悬停、按下和切换控件。').muted(),
        const ColorComparison(),
      ]).gap(16));
}
