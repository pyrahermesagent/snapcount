import 'package:flutter_test/flutter_test.dart';

import 'package:snapcount/main.dart';

void main() {
  testWidgets('Welcome screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const SnapCountApp());
    await tester.pump();

    // The app title is shown on the welcome screen. Model checks hit
    // platform channels, which are unavailable in widget tests — the
    // screen falls back to its error state, but the header stays visible.
    expect(find.text('SnapCount'), findsOneWidget);
  });
}
