import 'package:intl/intl.dart';

String capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String humanDuration(Duration duration) {
  if (duration.isNegative) return 'уже пора';
  if (duration.inDays > 0) {
    final hours = duration.inHours % 24;
    return '${duration.inDays} д${hours > 0 ? ' $hours ч' : ''}';
  }
  if (duration.inHours > 0) {
    final minutes = duration.inMinutes % 60;
    return '${duration.inHours} ч${minutes > 0 ? ' $minutes мин' : ''}';
  }
  if (duration.inMinutes > 0) {
    return '${duration.inMinutes} мин';
  }
  return 'меньше минуты';
}

String overdueLabel(Duration overdue) {
  if (overdue.inMinutes < 1) return 'пора принимать';
  if (overdue.inHours > 0) {
    return 'просрочено ${overdue.inHours} ч ${overdue.inMinutes % 60} мин';
  }
  return 'просрочено ${overdue.inMinutes} мин';
}

String dayLabel(DateTime day, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'Сегодня';
  if (diff == 1) return 'Вчера';
  return capitalize(DateFormat('d MMMM, EEEE', 'ru_RU').format(day));
}

String greeting(DateTime now) {
  if (now.hour < 5) return 'Доброй ночи';
  if (now.hour < 12) return 'Доброе утро';
  if (now.hour < 18) return 'Добрый день';
  return 'Добрый вечер';
}

String formatDate(DateTime date) =>
    DateFormat('d MMMM yyyy', 'ru_RU').format(date);

String formatTime(DateTime date) => DateFormat('HH:mm').format(date);

String formatClock(DateTime date) => DateFormat('HH:mm:ss').format(date);

String formatDateTimeShort(DateTime date) =>
    DateFormat('d MMM, HH:mm', 'ru_RU').format(date);
