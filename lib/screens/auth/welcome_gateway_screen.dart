import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/auth_service.dart';
import '../../widgets/buttons/clash_button.dart';

class WelcomeGatewayScreen extends StatefulWidget {
  const WelcomeGatewayScreen({super.key});

  @override
  State<WelcomeGatewayScreen> createState() => _WelcomeGatewayScreenState();
}

class _WelcomeGatewayScreenState extends State<WelcomeGatewayScreen> {
  int _activeAuthTab = 0; // 0: Quick Guest, 1: Mobile Phone

  // Guest controllers
  final TextEditingController _nicknameCtrl = TextEditingController();
  String _selectedAvatar = '♚';
  final List<Map<String, String>> _guestAvatars = [
    {'avatar': '♚', 'label': 'Imperial'},
    {'avatar': '🦁', 'label': 'Beast'},
    {'avatar': '⚡', 'label': 'Thunder'},
    {'avatar': '👑', 'label': 'Monarch'},
  ];

  // Mobile OTP controllers
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  bool _otpSent = false;
  String? _devCode;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _rollRandomName();
  }

  void _rollRandomName() {
    setState(() {
      _nicknameCtrl.text = AuthService.generateRandomName();
    });
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGuestEnter() async {
    final nickname = _nicknameCtrl.text.trim();
    setState(() => _isLoading = true);
    await AuthService().setupGuestProfile(
      nickname: nickname.isEmpty ? 'Grandmaster' : nickname,
      avatar: _selectedAvatar,
    );
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSendOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid mobile number'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    final result = await AuthService().requestOtp(phone);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (result.sent) {
        _otpSent = true;
        _devCode = result.devCode;
        _otpCtrl.text = result.devCode ?? '';
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.sent ? 'We sent a code to $phone' : (result.error ?? 'Could not send the code.')),
        backgroundColor: result.sent ? const Color(0xFF2ED573) : Colors.redAccent,
      ),
    );
  }

  void _changeNumber() {
    setState(() {
      _otpSent = false;
      _devCode = null;
      _otpCtrl.clear();
    });
  }

  Future<void> _handleVerifyOtp() async {
    if (_otpCtrl.text.trim().length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter the 6-digit code from your messages'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    final error = await AuthService().verifyOtp(
      phoneNumber: _phoneCtrl.text.trim(),
      otp: _otpCtrl.text.trim(),
      name: _nicknameCtrl.text.trim().isNotEmpty ? _nicknameCtrl.text.trim() : 'Grandmaster',
      avatar: _selectedAvatar,
    );
    if (mounted) {
      setState(() => _isLoading = false);
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: Stack(
        children: [
          // Background Chess Poster Image
          Positioned.fill(
            child: Image.asset(
              'assets/images/chess_bg.jpg',
              fit: BoxFit.cover,
            ),
          ),
          // Elegant Dark Vignette & Gradient Overlay
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF090D16).withValues(alpha: 0.80),
                    const Color(0xFF0F172A).withValues(alpha: 0.86),
                    const Color(0xFF080C14).withValues(alpha: 0.94),
                  ],
                ),
              ),
            ),
          ),
          // Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Royal Crown & Branding Header
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF9500).withValues(alpha: 0.4),
                              blurRadius: 20,
                              spreadRadius: 3,
                            ),
                          ],
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                        child: const Center(
                          child: Text('👑', style: TextStyle(fontSize: 44)),
                        ),
                      ),
                    const SizedBox(height: 14),

                    const Text(
                      'GRANDMASTER CHESS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        shadows: [
                          Shadow(
                            color: Color(0xFF00D2D3),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Enter the Arena of Champions',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),

                    // Auth Switcher Pill
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151C28),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF2A364F), width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildAuthTabButton(
                              index: 0,
                              label: '⚡ Quick Guest',
                            ),
                          ),
                          Expanded(
                            child: _buildAuthTabButton(
                              index: 1,
                              label: '📱 Mobile Login',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Auth Body Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131926),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFF253248), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: _activeAuthTab == 0
                          ? _buildGuestSetupView()
                          : _buildMobileLoginView(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

  Widget _buildAuthTabButton({required int index, required String label}) {
    final isSelected = _activeAuthTab == index;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _activeAuthTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2ED573) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildNicknameField() {
    return TextField(
      controller: _nicknameCtrl,
      maxLength: 20,
      textInputAction: TextInputAction.done,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        counterText: '',
        hintText: 'e.g. RoyalKnight',
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIcon: const Icon(Icons.shield_outlined, color: Color(0xFFFFD700), size: 20),
        suffixIcon: IconButton(
          icon: const Icon(Icons.casino_outlined, color: Color(0xFFFFD700), size: 22),
          tooltip: 'Randomize Name',
          onPressed: _rollRandomName,
        ),
        filled: true,
        fillColor: const Color(0xFF0A0F18),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2B3A52)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2B3A52)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFFD700), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildAvatarPicker() {
    return Row(
      children: _guestAvatars.map((item) {
        final isSelected = _selectedAvatar == item['avatar'];
        return Expanded(
          child: Semantics(
            button: true,
            selected: isSelected,
            label: '${item['label']} avatar',
            excludeSemantics: true,
            child: GestureDetector(
            onTap: () => setState(() => _selectedAvatar = item['avatar']!),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFFF9500).withValues(alpha: 0.15)
                    : const Color(0xFF0A0F18),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? const Color(0xFFFFD700) : const Color(0xFF253349),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Text(item['avatar']!, style: const TextStyle(fontSize: 26)),
                  const SizedBox(height: 3),
                  Text(
                    item['label']!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? const Color(0xFFFFD700) : Colors.white60,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGuestSetupView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Grandmaster Nickname',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        _buildNicknameField(),
        const SizedBox(height: 18),

        const Text(
          'Choose Champion Avatar',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),

        _buildAvatarPicker(),
        const SizedBox(height: 18),

        // Welcome Bonus Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFF9500).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFF9500).withValues(alpha: 0.4)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('🎁 ', style: TextStyle(fontSize: 16)),
              Flexible(
                child: Text(
                  'Welcome Bonus: 600 Gold Coins + 50 Gems!',
                  style: TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 3D Battle Button
        ClashButton(
          text: '⚔️ ENTER THE ARENA (GUEST)',
          subtitle: 'Instant Access • Free 600 Coins',
          style: ClashButtonStyle.gold,
          height: 52,
          fontSize: 14,
          isLoading: _isLoading,
          onPressed: _handleGuestEnter,
        ),
      ],
    );
  }

  Widget _buildMobileLoginView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Mobile Number',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          // The number is locked once a code is sent; "Change number" below
          // unlocks it.
          readOnly: _otpSent,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(16),
          ],
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            hintText: '+91 98765 43210',
            hintStyle: const TextStyle(color: Colors.white38),
            prefixIcon: const Icon(Icons.phone_android, color: Color(0xFF2ED573), size: 20),
            filled: true,
            fillColor: const Color(0xFF0A0F18),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF2B3A52)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF2B3A52)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF2ED573), width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (!_otpSent) ...[
          ClashButton(
            text: 'SEND CODE',
            subtitle: 'We text you a 6-digit code',
            style: ClashButtonStyle.blue,
            height: 48,
            fontSize: 13,
            isLoading: _isLoading,
            onPressed: _handleSendOtp,
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF2ED573).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF2ED573)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline, color: Color(0xFF2ED573), size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _devCode != null ? 'Test server code: $_devCode' : 'Code sent by SMS',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF2ED573),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // A typo in the number used to leave no way back short of
          // restarting the app.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _isLoading ? null : _changeNumber,
                child: const Text('Change number'),
              ),
              TextButton(
                onPressed: _isLoading ? null : _handleSendOtp,
                child: const Text('Send a new code'),
              ),
            ],
          ),
          const SizedBox(height: 4),

          const Text(
            'Enter the 6-Digit Code',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),

          TextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              letterSpacing: 8,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••••',
              hintStyle: const TextStyle(color: Colors.white24, letterSpacing: 8),
              filled: true,
              fillColor: const Color(0xFF0A0F18),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2B3A52)),
              ),
              // Same quiet border as the other fields when not focused.
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2B3A52)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF2ED573), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // New phone accounts start with this name and avatar. A number
          // that already has an account keeps its own.
          const Text(
            'Your Name and Avatar',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Used if this number is new. If you already have an account, it keeps its name.',
            style: TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 6),
          _buildNicknameField(),
          const SizedBox(height: 10),
          _buildAvatarPicker(),
          const SizedBox(height: 14),

          ClashButton(
            text: 'VERIFY & PLAY NOW',
            subtitle: 'Check your messages for the code',
            style: ClashButtonStyle.green,
            height: 48,
            fontSize: 13,
            isLoading: _isLoading,
            onPressed: _handleVerifyOtp,
          ),
        ],
      ],
    );
  }
}
