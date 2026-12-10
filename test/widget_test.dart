import 'package:flutter_test/flutter_test.dart';
import 'package:delivery_app/main.dart';

void main() {
  testWidgets('FreshiesDeliveryApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FreshiesDeliveryApp());
    expect(find.byType(FreshiesDeliveryApp), findsOneWidget);
  });
}
