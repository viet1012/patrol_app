import 'package:flutter/material.dart';

import 'package:chuphinh/shared/festival/festival_theme.dart';

/// Màn hình chờ khi đang khôi phục phiên đăng nhập (sau F5 / mở link).
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Lễ hội: dùng màu AppBar của lễ để chuyển sang Home/Login liền mạch.
    return Scaffold(
      backgroundColor: FestivalTheme.current.appBar,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image(
              image: AssetImage('assets/flags/favicon.png'),
              width: 96,
              height: 96,
            ),
            SizedBox(height: 20),
            Text(
              'S-Patrol',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 24),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
