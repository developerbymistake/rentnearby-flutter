abstract final class NotificationInboxStrings {
  static const String title = 'Notifications';
  static const String settings = 'Notification settings';
  static const String moreOptions = 'More options';
  static const String markAllRead = 'Mark all read';
  static const String all = 'All';
  static const String clearAll = 'Clear All';
  static const String clearAllTitle = 'Clear all notifications?';
  static const String clearAllBody = 'This removes every notification in this list. You cannot undo this.';
  static const String cleared = 'Notifications cleared';
  static const String cancel = 'Cancel';
  static const String empty = 'No notifications yet.';
  static const String emptyUnread = 'No unread notifications.';
  static const String emptyRequests = 'No requests right now.';

  static String unread(int n) => n > 0 ? 'Unread $n' : 'Unread';
}
