class EventSearchStrings {
  EventSearchStrings._();

  static const String pausedLine = 'Search is paused for a minute after a few failed tries. Pick a place from the list below.';
  static String outsideTitle(String city) => city.isEmpty ? 'Only places outside your city matched' : 'Only places outside $city matched';
  static const String outsideLine = 'An event is in your own city. Try another name, or pick a place from the list.';
}
