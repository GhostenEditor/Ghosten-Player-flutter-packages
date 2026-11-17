// ignore_for_file: avoid_dynamic_calls

final int year = DateTime.now().year;

class Log {
  Log.fromJson(dynamic json)
    : level = LogLevel.fromInt(json['level']),
      time = DateTime.tryParse('$year-${json['dateTime']}'),
      tag = json['tag'],
      message = json['message'],
      raw = json['raw'];

  final LogLevel level;
  final DateTime? time;
  final String message;
  final String? tag;
  final String raw;
}

class LogPage {
  LogPage.fromJson(dynamic json)
    : data = (json['data'] as List).cast().map(Log.fromJson).toList(),
      cursor = json['cursor'],
      filename = json['filename'],
      isEnd = json['isEnd'];
  final List<Log> data;
  final int cursor;
  final bool isEnd;
  final String filename;
}

enum LogLevel {
  error,
  warn,
  info,
  debug,
  trace,
  unknown;

  static LogLevel fromInt(int index) {
    if (index < 0 || index >= LogLevel.values.length) {
      return .unknown;
    }
    return LogLevel.values.elementAt(index);
  }
}
