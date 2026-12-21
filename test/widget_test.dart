import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/main.dart';
import 'package:chess_app/services/auth_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ChessApp renders WelcomeGatewayScreen when no profile is stored', (WidgetTester tester) async {
    await tester.pumpWidget(const ChessApp());
    await tester.pumpAndSettle();

    // App is gated: shows Welcome Gateway with branding and onboarding options
    expect(find.text('GRANDMASTER CHESS'), findsOneWidget);
    expect(find.text('Enter the Arena of Champions'), findsOneWidget);
    expect(find.text('⚡ Quick Guest'), findsOneWidget);
    expect(find.text('📱 Mobile Login'), findsOneWidget);
  });

  testWidgets('ChessApp renders main gaming screen with Play tab when profile is stored', (WidgetTester tester) async {
    // Setup a stored guest profile
    await AuthService().setupGuestProfile(nickname: 'GrandmasterTester', avatar: '♚');

    await tester.pumpWidget(const ChessApp());
    await tester.pumpAndSettle();

    // Main gaming screen renders with decluttered Clash Royale style Play Tab
    expect(find.text('Grandmaster Citadel'), findsWidgets);
    expect(find.text('BATTLE NOW'), findsOneWidget);
    expect(find.text('Online • Blitz'), findsOneWidget);
    expect(find.text('RANKED'), findsOneWidget);
    expect(find.textContaining('Daily Puzzle • '), findsOneWidget);
    expect(find.text('BATTLE'), findsOneWidget); // Bottom nav bar

    // Tap mode switcher opens mode selection sheet with all 4 modes
    await tester.tap(find.text('Online • Blitz'));
    await tester.pumpAndSettle();

    expect(find.text('Play Online'), findsOneWidget);
    expect(find.text('Play vs Computer'), findsOneWidget);
    expect(find.text('Play with Friends'), findsOneWidget);
    expect(find.text('Pass & Play'), findsOneWidget);
  });
}
