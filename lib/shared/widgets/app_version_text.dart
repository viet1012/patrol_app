import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';

import 'package:chuphinh/shared/animations/glow_title.dart';

class AppVersionText extends StatelessWidget {
  /// false: glow cố định, không animate.
  final bool animate;

  const AppVersionText({super.key, this.animate = true});

  /// Tải 1 lần cho cả phiên. Trước đây future tạo trong build: mỗi lần màn
  /// cha rebuild (vd. gõ phím ở login) lại tải version.json và nháy "V...".
  static final Future<String> _version = _getVersion();

  static Future<String> _getVersion() async {
    final info = await PackageInfo.fromPlatform();
    // info.version = 1.9.4, info.buildNumber = 58
    // return 'V${info.version}+${info.buildNumber}';
    return 'V${info.version}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _version,
      builder: (_, snap) {
        final text = snap.data ?? 'V...';
        return EmbossGlowTitle(text: text, fontSize: 13, animate: animate);
      },
    );
  }
}
