import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/navigation/clash_bottom_nav_bar.dart';
import '../widgets/top_hud_widget.dart';
import 'tabs/community_tab.dart';
import 'tabs/inventory_tab.dart';
import 'tabs/play_tab.dart';
import 'tabs/profile_tab.dart';
import 'tabs/shop_tab.dart';

class MainGamingScreen extends StatefulWidget {
  final int initialTabIndex;

  const MainGamingScreen({
    super.key,
    this.initialTabIndex = 2, // Default: Play / Battle Arena Tab
  });

  @override
  State<MainGamingScreen> createState() => _MainGamingScreenState();
}

class _MainGamingScreenState extends State<MainGamingScreen> {
  late int _currentTabIndex;

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTabIndex;
  }

  void _switchTab(int index) {
    if (index >= 0 && index < 5) {
      setState(() => _currentTabIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFF090D16),
          body: Column(
            children: [
              // Unified Clash Royale Currency & Header HUD
              TopHudWidget(
                onProfileTap: () => _switchTab(4),
                onCoinsTap: () => _switchTab(0),
                onGemsTap: () => _switchTab(0),
                onInventoryTap: () => _switchTab(1),
              ),

              // IndexedStack holding all 5 tabs in memory for instant switching
              // The HUD above already pads for the status bar and notch, so
              // the tabs must not add that top inset a second time.
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: IndexedStack(
                  index: _currentTabIndex,
                  children: [
                    const ShopTab(),
                    const InventoryTab(),
                    PlayTab(onSwitchToShop: () => _switchTab(0)),
                    const CommunityTab(),
                    const ProfileTab(),
                  ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: ClashBottomNavBar(
            currentIndex: _currentTabIndex,
            onTabSelected: _switchTab,
          ),
        );
      },
    );
  }
}
