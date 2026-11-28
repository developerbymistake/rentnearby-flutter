abstract final class NotificationInboxStrings {
  static const String title = 'Notifications';
  static const String settings = 'Notification settings';
  static const String moreOptions = 'More options';
  static const String markAllRead = 'Mark all read';
  static const String all = 'All';
  static const String noUnread = 'No unread notifications';

  static String unread(int n) => n > 0 ? 'Unread $n' : 'Unread';
}
