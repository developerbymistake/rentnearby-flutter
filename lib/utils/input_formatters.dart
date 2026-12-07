import 'package:flutter/services.dart';

/// Denies emoji and other pictographic/symbol characters — used on any
/// free-text search field where matching against real place/city names is
/// the only valid input; emoji can never match and are easy to trigger by
/// accident via the emoji keyboard.
final List<TextInputFormatter> noEmojiInputFormatters = [
  FilteringTextInputFormatter.deny(
    RegExp(
      '[\u{1F000}-\u{1FAFF}\u{E0020}-\u{E007F}'
      '\u{231A}\u{231B}\u{23E9}-\u{23F3}\u{23F8}-\u{23FA}'
      '\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{20E3}\u{FE0F}\u{200D}]',
      unicode: true,
    ),
  ),
];
