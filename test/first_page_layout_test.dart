import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/main.dart';
import 'package:chess_app/services/auth_service.dart';
import 'package:chess_app/widgets/navigation/clash_bottom_nav_bar.dart';
import 'package:chess_app/widgets/top_hud_widget.dart';

/// Phone screens in logical pixels, with the notch and home-indicator insets
/// they have on a real device.
const _phones = <String, (Size, EdgeInsets)>{
  'small 320x568 (iPhone SE 1st gen)': (Size(320, 568), EdgeInsets.only(top: 20)),
  'common Android 360x640': (Size(360, 640), EdgeInsets.only(top: 24)),
  'notched 375x812 (iPhone X/13 mini)': (Size(375, 812), EdgeInsets.only(top: 44, bottom: 34)),
  'tall Android 412x915': (Size(412, 915), EdgeInsets.only(top: 32, bottom: 16)),
  'large 430x932 (iPhone Pro Max)': (Size(430, 932), EdgeInsets.only(top: 59, bottom: 34)),
};

void _usePhone(WidgetTester tester, Size size, EdgeInsets insets) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(
    top: insets.top,
    bottom: insets.bottom,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: insets.top,
    bottom: insets.bottom,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
    tester.view.resetViewPadding();
  });
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService().logout();
  });

  group('First page lays out on every phone size', () {
    for (final entry in _phones.entries) {
      final (size, insets) = entry.value;

      testWidgets('welcome screen: ${entry.key}', (tester) async {
        _usePhone(tester, size, insets);
        await tester.pumpWidget(const ChessApp());
        await tester.pumpAndSettle();
        expect(find.text('GRANDMASTER CHESS'), findsOneWidget);

        await tester.tap(find.text('📱 Mobile Login'));
        await tester.pumpAndSettle();
        expect(find.text('SEND CODE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('home screen: ${entry.key}', (tester) async {
        _usePhone(tester, size, insets);
        await AuthService().setupGuestProfile(
          nickname: 'AVeryLongGrandmasterNickname',
          avatar: '♚',
        );
        await tester.pumpWidget(const ChessApp());
        await tester.pumpAndSettle();

        expect(find.text('BATTLE NOW'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // The bottom bar sits above the home indicator, not under it.
        final barBottom = tester.getBottomLeft(find.text('Profile')).dy;
        expect(barBottom, lessThanOrEqualTo(size.height - insets.bottom));
      });
    }

    testWidgets('home screen with large system text (asked 1.6x, capped at 1.3x) on 360x740', (tester) async {
      _usePhone(tester, const Size(360, 740), const EdgeInsets.only(top: 24));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await AuthService().setupGuestProfile(nickname: 'BigText', avatar: '♚');
      await tester.pumpWidget(const ChessApp());
      await tester.pumpAndSettle();
      expect(find.text('BATTLE NOW'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the tabs do not repeat the notch gap below the top bar', (tester) async {
    _usePhone(tester, const Size(375, 812), const EdgeInsets.only(top: 44, bottom: 34));
    await AuthService().setupGuestProfile(nickname: 'Notch', avatar: '♚');
    await tester.pumpWidget(const ChessApp());
    await tester.pumpAndSettle();

    final hudBottom = tester.getBottomLeft(find.byType(TopHudWidget)).dy;
    final divisionTop = tester.getTopLeft(find.text('Grandmaster Citadel').first).dy;
    // Before the fix the Play tab added the 44px notch inset again here.
    expect(divisionTop - hudBottom, lessThan(40));

    final barTop = tester.getTopLeft(find.byType(ClashBottomNavBar)).dy;
    expect(812 - barTop, 74 + 34);
  });

  test('big balances are shortened in the top bar', () {
    expect(compactHudNumber(600), '600');
    expect(compactHudNumber(9950), '9950');
    expect(compactHudNumber(12500), '12.5K');
    expect(compactHudNumber(100000), '100K');
    expect(compactHudNumber(3400000), '3.4M');
  });
}
