import 'package:flutter/material.dart';

import 'official_chat_strings.dart';

class OfficialLogo extends StatelessWidget {
  const OfficialLogo({super.key});

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Image.asset(OfficialChatStrings.logoAsset, fit: BoxFit.cover),
  );
}
