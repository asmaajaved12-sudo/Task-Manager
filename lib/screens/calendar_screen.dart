import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/notification_service.dart';
import '../services/task_storage.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  Timer? _refreshTimer;

  late DateTime selectedDate;
  late DateTime visibleMonth;

  static const Duration dueSoonDuration = Duration(minutes: 60);

  static const List<String> weekDays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    final DateTime now = DateTime.now();

    selectedDate = _dateOnly(now);

    visibleMonth = DateTime(now.year, now.month);

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      setState(() {});
    });
  }

  // ============================================================
  // DATE HELPERS
  // ============================================================

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  bool _isToday(DateTime date) {
    return _sameDay(date, DateTime.now());
  }

  // ============================================================
  // TIME HELPERS
  // ============================================================

  TimeOfDay _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        if (parts.length < 2) {
          return TimeOfDay.now();
        }

        final List<String> pieces = parts[0].split(':');

        if (pieces.length < 2) {
          return TimeOfDay.now();
        }

        int hour = int.parse(pieces[0]);

        final int minute = int.parse(pieces[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> pieces = time.split(':');

      if (pieces.length < 2) {
        return TimeOfDay.now();
      }

      return TimeOfDay(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      );
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  DateTime _taskDueDateTime(TaskModel task) {
    final TimeOfDay time = _parseTime(task.time);

    return DateTime(
      task.date.year,
      task.date.month,
      task.date.day,
      time.hour,
      time.minute,
    );
  }

  // ============================================================
  // STATUS
  // ============================================================

  bool _isOverdue(TaskModel task) {
    if (task.completed) {
      return false;
    }

    return _taskDueDateTime(task).isBefore(DateTime.now());
  }

  bool _isDueSoon(TaskModel task) {
    if (task.completed) {
      return false;
    }

    final DateTime now = DateTime.now();

    final DateTime due = _taskDueDateTime(task);

    if (!due.isAfter(now)) {
      return false;
    }

    return due.difference(now) <= dueSoonDuration;
  }

  String _dueSoonText(TaskModel task) {
    final Duration remaining = _taskDueDateTime(
      task,
    ).difference(DateTime.now());

    final int minutes = remaining.inMinutes;

    if (minutes <= 0) {
      return 'Due now';
    }

    if (minutes == 1) {
      return 'Due in 1 min';
    }

    if (minutes < 60) {
      return 'Due in $minutes mins';
    }

    return 'Due in 1 hour';
  }

  // ============================================================
  // TASKS FOR DATE
  // ============================================================

  List<TaskModel> _tasksForDate(DateTime date) {
    final List<TaskModel> result = taskList.where((task) {
      return _sameDay(task.date, date);
    }).toList();

    result.sort((first, second) {
      if (first.completed && !second.completed) {
        return 1;
      }

      if (!first.completed && second.completed) {
        return -1;
      }

      return _taskDueDateTime(first).compareTo(_taskDueDateTime(second));
    });

    return result;
  }

  // ============================================================
  // MONTH CELLS
  // ============================================================

  List<DateTime> _calendarDates() {
    final DateTime firstDay = DateTime(
      visibleMonth.year,
      visibleMonth.month,
      1,
    );

    // Monday = 1
    final int previousMonthDays = firstDay.weekday - 1;

    final DateTime startDate = firstDay.subtract(
      Duration(days: previousMonthDays),
    );

    return List<DateTime>.generate(42, (index) {
      return startDate.add(Duration(days: index));
    });
  }

  // ============================================================
  // MONTH NAVIGATION
  // ============================================================

  void _previousMonth() {
    final DateTime newMonth = DateTime(
      visibleMonth.year,
      visibleMonth.month - 1,
    );

    setState(() {
      visibleMonth = newMonth;

      selectedDate = DateTime(newMonth.year, newMonth.month, 1);
    });
  }

  void _nextMonth() {
    final DateTime newMonth = DateTime(
      visibleMonth.year,
      visibleMonth.month + 1,
    );

    setState(() {
      visibleMonth = newMonth;

      selectedDate = DateTime(newMonth.year, newMonth.month, 1);
    });
  }

  void _goToToday() {
    final DateTime now = DateTime.now();

    setState(() {
      selectedDate = _dateOnly(now);

      visibleMonth = DateTime(now.year, now.month);
    });
  }

  void _selectDate(DateTime date) {
    setState(() {
      selectedDate = _dateOnly(date);

      if (date.month != visibleMonth.month || date.year != visibleMonth.year) {
        visibleMonth = DateTime(date.year, date.month);
      }
    });
  }

  // ============================================================
  // COMPLETE TASK
  // ============================================================

  Future<void> _completeTask(TaskModel task) async {
    if (task.completed) {
      return;
    }

    task.completed = true;
    task.completedAt = DateTime.now();

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          task.repeat != 'None'
              ? '"${task.title}" completed. Next occurrence created.'
              : '"${task.title}" completed',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoCompletion(task);
          },
        ),
      ),
    );
  }

  // ============================================================
  // UNDO COMPLETE
  // ============================================================

  Future<void> _undoCompletion(TaskModel task) async {
    task.completed = false;
    task.completedAt = null;

    // Save first because TaskStorage also handles
    // recurring-task generated occurrences.
    await TaskStorage.saveTasks();

    await _restoreReminder(task);

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // MARK PENDING
  // ============================================================

  Future<void> _markPending(TaskModel task) async {
    if (!task.completed) {
      return;
    }

    final DateTime? previousCompletedAt = task.completedAt;

    task.completed = false;
    task.completedAt = null;

    await TaskStorage.saveTasks();

    await _restoreReminder(task);

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('"${task.title}" marked Pending'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoPending(task, previousCompletedAt);
          },
        ),
      ),
    );
  }

  Future<void> _undoPending(
    TaskModel task,
    DateTime? previousCompletedAt,
  ) async {
    task.completed = true;

    task.completedAt = previousCompletedAt ?? DateTime.now();

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  Future<void> _toggleTask(TaskModel task, bool value) async {
    if (value) {
      await _completeTask(task);
    } else {
      await _markPending(task);
    }
  }

  // ============================================================
  // REMINDER
  // ============================================================

  Future<void> _restoreReminder(TaskModel task) async {
    if (task.completed) {
      return;
    }

    final DateTime due = _taskDueDateTime(task);

    if (!due.isAfter(DateTime.now())) {
      return;
    }

    await NotificationService.scheduleTaskReminder(
      id: task.notificationId,
      title: task.title,
      description: task.description,
      scheduledDateTime: due,
    );
  }

  // ============================================================
  // OPEN DETAILS
  // ============================================================

  Future<void> _openTaskDetails(TaskModel task) async {
    await Navigator.pushNamed(context, '/task-details', arguments: task);

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // ADD TASK FOR SELECTED DATE
  // ============================================================

  Future<void> _addTaskForSelectedDate() async {
    await Navigator.pushNamed(
      context,
      '/add-task',
      arguments: {'initialDate': selectedDate},
    );

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refresh() async {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // CALENDAR MARKER DATA
  // ============================================================

  bool _dateHasPending(DateTime date) {
    return taskList.any(
      (task) =>
          _sameDay(task.date, date) && !task.completed && !_isOverdue(task),
    );
  }

  bool _dateHasCompleted(DateTime date) {
    return taskList.any((task) => _sameDay(task.date, date) && task.completed);
  }

  bool _dateHasOverdue(DateTime date) {
    return taskList.any(
      (task) => _sameDay(task.date, date) && _isOverdue(task),
    );
  }

  int _dateTaskCount(DateTime date) {
    return taskList.where((task) => _sameDay(task.date, date)).length;
  }

  // ============================================================
  // CALENDAR DAY
  // ============================================================

  Widget _calendarDay(DateTime date) {
    final bool selected = _sameDay(date, selectedDate);

    final bool today = _isToday(date);

    final bool currentMonth =
        date.month == visibleMonth.month && date.year == visibleMonth.year;

    final int count = _dateTaskCount(date);

    final bool hasPending = _dateHasPending(date);

    final bool hasCompleted = _dateHasCompleted(date);

    final bool hasOverdue = _dateHasOverdue(date);

    final ColorScheme colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            _selectDate(date);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: selected
                  ? colors.primary
                  : today
                  ? colors.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: today && !selected
                  ? Border.all(color: colors.primary)
                  : null,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected || today
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: selected
                          ? colors.onPrimary
                          : currentMonth
                          ? null
                          : Colors.grey,
                    ),
                  ),
                ),

                if (count > 0)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: selected ? colors.onPrimary : colors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          color: selected ? colors.primary : colors.onPrimary,
                        ),
                      ),
                    ),
                  ),

                if (count > 0)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasOverdue)
                          _calendarDot(Colors.red, selected: selected),

                        if (hasPending)
                          _calendarDot(
                            selected
                                ? colors.onPrimary
                                : const Color(0xFF2456DF),
                            selected: selected,
                          ),

                        if (hasCompleted)
                          _calendarDot(
                            selected
                                ? colors.onPrimary
                                : const Color(0xFF087A55),
                            selected: selected,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _calendarDot(Color color, {required bool selected}) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  // ============================================================
  // CALENDAR
  // ============================================================

  Widget _calendar() {
    final List<DateTime> dates = _calendarDates();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          // ====================================================
          // MONTH HEADER
          // ====================================================
          Row(
            children: [
              IconButton(
                tooltip: 'Previous Month',
                onPressed: _previousMonth,
                icon: const Icon(Icons.chevron_left),
              ),

              Expanded(
                child: Text(
                  '${monthNames[visibleMonth.month - 1]} ${visibleMonth.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Next Month',
                onPressed: _nextMonth,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),

          TextButton.icon(
            onPressed: _goToToday,
            icon: const Icon(Icons.today, size: 17),
            label: const Text('Today'),
          ),

          const SizedBox(height: 5),

          // ====================================================
          // WEEK DAYS
          // ====================================================
          Row(
            children: weekDays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 6),

          // ====================================================
          // DAYS
          // ====================================================
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: dates.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) {
              return _calendarDay(dates[index]);
            },
          ),

          const SizedBox(height: 9),

          // ====================================================
          // LEGEND
          // ====================================================
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 7,
            children: [
              _legendItem(color: Colors.red, text: 'Overdue'),

              _legendItem(color: const Color(0xFF2456DF), text: 'Pending'),

              _legendItem(color: const Color(0xFF087A55), text: 'Completed'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem({required Color color, required String text}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),

        const SizedBox(width: 5),

        Text(text, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  // ============================================================
  // SELECTED DATE TITLE
  // ============================================================

  String _selectedDateTitle() {
    if (_sameDay(selectedDate, DateTime.now())) {
      return 'Today';
    }

    final DateTime tomorrow = _dateOnly(
      DateTime.now(),
    ).add(const Duration(days: 1));

    if (_sameDay(selectedDate, tomorrow)) {
      return 'Tomorrow';
    }

    return '${selectedDate.day} ${monthNames[selectedDate.month - 1]} ${selectedDate.year}';
  }

  // ============================================================
  // SUMMARY
  // ============================================================

  Widget _selectedDateSummary(List<TaskModel> tasks) {
    final int total = tasks.length;

    final int completed = tasks.where((task) => task.completed).length;

    final int pending = tasks.where((task) => !task.completed).length;

    final int overdue = tasks.where(_isOverdue).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _selectedDateTitle(),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Text(
                '$total ${total == 1 ? 'task' : 'tasks'}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(
                child: _summaryValue(
                  title: 'Pending',
                  value: pending,
                  color: const Color(0xFF2456DF),
                  icon: Icons.pending_actions,
                ),
              ),

              const SizedBox(width: 7),

              Expanded(
                child: _summaryValue(
                  title: 'Done',
                  value: completed,
                  color: const Color(0xFF087A55),
                  icon: Icons.task_alt,
                ),
              ),

              const SizedBox(width: 7),

              Expanded(
                child: _summaryValue(
                  title: 'Overdue',
                  value: overdue,
                  color: Colors.red,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryValue({
    required String title,
    required int value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 19),

          const SizedBox(height: 4),

          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          Text(title, style: TextStyle(color: color, fontSize: 10)),
        ],
      ),
    );
  }

  // ============================================================
  // DUE SOON ALERT
  // ============================================================

  Widget? _dueSoonAlert(List<TaskModel> tasks) {
    final List<TaskModel> dueSoonTasks = tasks.where(_isDueSoon).toList();

    if (dueSoonTasks.isEmpty) {
      return null;
    }

    dueSoonTasks.sort((first, second) {
      return _taskDueDateTime(first).compareTo(_taskDueDateTime(second));
    });

    final TaskModel nearest = dueSoonTasks.first;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_outlined, color: Colors.orange),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Task Due Soon',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 2),

                Text(
                  '${nearest.title} â€¢ ${_dueSoonText(nearest)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CATEGORY COLOR
  // ============================================================

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'work':
        return const Color(0xFF2456DF);

      case 'study':
        return const Color(0xFF7B3FE4);

      case 'personal':
        return const Color(0xFF00897B);

      default:
        return Colors.blueGrey;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;

      case 'medium':
        return const Color(0xFFB06A00);

      default:
        return const Color(0xFF087A55);
    }
  }

  // ============================================================
  // BADGE
  // ============================================================

  Widget _badge({required String text, required Color color, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 12),

            const SizedBox(width: 4),
          ],

          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TASK CARD
  // ============================================================

  Widget _taskCard(TaskModel task) {
    final bool overdue = _isOverdue(task);

    final bool dueSoon = _isDueSoon(task);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          _openTaskDetails(task);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 5, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.completed,
                onChanged: (value) {
                  if (value != null) {
                    _toggleTask(task, value);
                  }
                },
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (task.pinned) ...[
                          const Icon(
                            Icons.push_pin,
                            color: Colors.orange,
                            size: 14,
                          ),

                          const SizedBox(width: 4),
                        ],

                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: task.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: task.completed ? Colors.grey : null,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (task.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),

                      Text(
                        task.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 7),

                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _badge(
                          text: task.category,
                          color: _categoryColor(task.category),
                        ),

                        _badge(
                          text: task.priority,
                          color: _priorityColor(task.priority),
                        ),

                        if (task.repeat != 'None')
                          _badge(
                            text: task.repeat,
                            color: Colors.purple,
                            icon: Icons.repeat,
                          ),

                        if (overdue)
                          _badge(text: 'Overdue', color: Colors.red)
                        else if (dueSoon)
                          _badge(
                            text: _dueSoonText(task),
                            color: Colors.orange,
                            icon: Icons.timer_outlined,
                          )
                        else if (task.completed)
                          _badge(
                            text: 'Completed',
                            color: Colors.green,
                            icon: Icons.task_alt,
                          ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 14,
                          color: overdue ? Colors.red : Colors.grey,
                        ),

                        const SizedBox(width: 5),

                        Text(
                          task.time,
                          style: TextStyle(
                            fontSize: 12,
                            color: overdue ? Colors.red : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Task Details',
                onPressed: () {
                  _openTaskDetails(task);
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY SELECTED DATE
  // ============================================================

  Widget _emptySelectedDate() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 35),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_available_outlined,
            size: 52,
            color: Colors.grey,
          ),

          const SizedBox(height: 10),

          const Text(
            'No tasks on this date',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 5),

          const Text(
            'Add a task directly to the selected date.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),

          const SizedBox(height: 13),

          FilledButton.icon(
            onPressed: _addTaskForSelectedDate,
            icon: const Icon(Icons.add),
            label: const Text('Add Task'),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<TaskModel> selectedTasks = _tasksForDate(selectedDate);

    final Widget? dueSoonAlert = _dueSoonAlert(selectedTasks);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Calendar',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Today',
            onPressed: _goToToday,
            icon: const Icon(Icons.today),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
          children: [
            // ==================================================
            // CALENDAR
            // ==================================================
            _calendar(),

            const SizedBox(height: 16),

            // ==================================================
            // SELECTED DATE SUMMARY
            // ==================================================
            _selectedDateSummary(selectedTasks),

            ?dueSoonAlert,

            const SizedBox(height: 18),

            // ==================================================
            // SELECTED DATE HEADER
            // ==================================================
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tasks',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                ),

                TextButton.icon(
                  onPressed: _addTaskForSelectedDate,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),

            const SizedBox(height: 7),

            // ==================================================
            // TASKS
            // ==================================================
            if (selectedTasks.isEmpty)
              _emptySelectedDate()
            else
              ...selectedTasks.map(_taskCard),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTaskForSelectedDate,
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _refreshTimer?.cancel();

    super.dispose();
  }
}
