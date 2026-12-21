import 'package:flutter_test/flutter_test.dart';
import 'package:novelis/app/novelis_app.dart';

void main() {
  testWidgets('Novelis opens the writing workspace', (tester) async {
    await tester.pumpWidget(const NovelisApp());
    await tester.pump();

    expect(find.text('Novelis'), findsOneWidget);
    expect(find.text('Yazı masan'), findsOneWidget);
  });
}
