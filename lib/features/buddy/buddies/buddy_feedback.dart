import '../../../config/error_messages.dart';
import '../../../utils/app_toast.dart';
import '../shared/buddy_result.dart';
import '../shared/strings_shared.dart';

abstract final class BuddyFeedback {
  static void writeFailed(BuddyResult<Object?> r, {ErrorAction action = ErrorAction.general}) {
    switch (r) {
      case BuddyOffline(slow: false):
        AppToast.error(BuddySharedStrings.needOnline);
      case BuddyOffline() || BuddyRefused():
        ErrorMessages.show(r, action: action, fallback: BuddySharedStrings.somethingWrong);
      case BuddyFailed():
        AppToast.error(BuddySharedStrings.somethingWrong);
      case BuddyOk():
        break;
    }
  }
}
