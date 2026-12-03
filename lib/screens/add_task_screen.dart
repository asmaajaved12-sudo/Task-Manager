import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_storage.dart';
import '../services/notification_service.dart';
import '../services/category_storage.dart';
import 'category_manager_screen.dart';

class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final TextEditingController titleController = TextEditingController();

  final TextEditingController descriptionController = TextEditingController();

  String priority = 'High';

  String category = 'Study';

  String repeat = 'None';

  DateTime selectedDate = DateTime.now();

  TimeOfDay selectedTime = TimeOfDay.now();

  TaskModel? editingTask;
  TaskModel? duplicateSource;

  DateTime? originalDueDateTime;

  String originalRepeat = 'None';

  bool editFutureOccurrences = false;

  bool dataLoaded = false;

  bool saving = false;

  bool categoriesLoaded = false;

  List<String> categories = List<String>.from(
    CategoryStorage.defaultCategories,
  );

  final List<int> linkedSeriesIds = [];

  static const List<String> repeatOptions = [
    'None',
    'Daily',
    'Weekly',
    'Monthly',
  ];

  // ============================================================
  // LOAD ROUTE DATA
  // ============================================================

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (dataLoaded) {
      return;
    }

    final Object? arguments = ModalRoute.of(context)?.settings.arguments;

    if (arguments is TaskModel) {
      _loadEditingTask(arguments, editFuture: false);
    } else if (arguments is Map) {
      final dynamic editingValue = arguments['editingTask'];

      final dynamic duplicateValue = arguments['duplicateTask'];

      if (editingValue is TaskModel) {
        _loadEditingTask(
          editingValue,
          editFuture: arguments['editFuture'] == true,
        );
      } else if (duplicateValue is TaskModel) {
        _loadDuplicateTask(duplicateValue);
      } else {
        final dynamic initialDateValue = arguments['initialDate'];

        if (initialDateValue is DateTime) {
          selectedDate = _dateOnly(initialDateValue);
        } else if (initialDateValue is String) {
          final DateTime? parsed = DateTime.tryParse(initialDateValue);

          if (parsed != null) {
            selectedDate = _dateOnly(parsed);
          }
        } else {
          selectedDate = _dateOnly(DateTime.now());
        }

        selectedTime = _defaultNewTaskTime();
      }
    } else {
      selectedDate = _dateOnly(DateTime.now());

      selectedTime = _defaultNewTaskTime();
    }

    dataLoaded = true;

    _loadCategories();
  }

  // ============================================================
  // LOAD CATEGORIES
  // ============================================================

  Future<void> _loadCategories() async {
    final List<String> loaded = await CategoryStorage.getAllCategories();

    if (category.trim().isNotEmpty &&
        !loaded.any((item) => item.toLowerCase() == category.toLowerCase())) {
      loaded.add(category);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      categories = loaded;

      categoriesLoaded = true;
    });
  }

  // ============================================================
  // MANAGE CATEGORIES
  // ============================================================

  Future<void> _manageCategories() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CategoryManagerScreen()),
    );

    await _loadCategories();
  }

  // ============================================================
  // LOAD EDIT
  // ============================================================

  void _loadEditingTask(TaskModel task, {required bool editFuture}) {
    editingTask = task;

    duplicateSource = null;

    editFutureOccurrences = editFuture;

    titleController.text = task.title;

    descriptionController.text = task.description;

    category = task.category;

    priority = task.priority;

    repeat = task.repeat;

    if (!repeatOptions.contains(repeat)) {
      repeat = 'None';
    }

    originalRepeat = repeat;

    selectedDate = _dateOnly(task.date);

    selectedTime = _parseTime(task.time);

    originalDueDateTime = _combineDateAndTime(selectedDate, selectedTime);

    linkedSeriesIds.clear();

    if (editFutureOccurrences) {
      _captureLinkedSeries(task);
    }
  }

  // ============================================================
  // DUPLICATE
  // ============================================================

  void _loadDuplicateTask(TaskModel source) {
    duplicateSource = source;

    editingTask = null;

    editFutureOccurrences = false;

    titleController.text = source.title;

    descriptionController.text = source.description;

    category = source.category;

    priority = source.priority;

    repeat = source.repeat;

    if (!repeatOptions.contains(repeat)) {
      repeat = 'None';
    }

    final TimeOfDay sourceTime = _parseTime(source.time);

    final DateTime sourceDue = _combineDateAndTime(source.date, sourceTime);

    if (sourceDue.isAfter(DateTime.now())) {
      selectedDate = _dateOnly(source.date);

      selectedTime = sourceTime;
    } else {
      selectedDate = _dateOnly(DateTime.now());

      selectedTime = _defaultNewTaskTime();
    }

    originalDueDateTime = null;

    linkedSeriesIds.clear();
  }

  // ============================================================
  // RECURRING
  // ============================================================

  bool _isRecurring(TaskModel task) {
    return task.repeat == 'Daily' ||
        task.repeat == 'Weekly' ||
        task.repeat == 'Monthly';
  }

  bool get _lockRepeatForSingleOccurrence {
    if (editingTask == null) {
      return false;
    }

    return !editFutureOccurrences && _isRecurring(editingTask!);
  }

  // ============================================================
  // SERIES
  // ============================================================

  void _captureLinkedSeries(TaskModel startTask) {
    final Set<int> visited = {};

    TaskModel? current = startTask;

    while (current != null) {
      if (visited.contains(current.notificationId)) {
        break;
      }

      visited.add(current.notificationId);

      linkedSeriesIds.add(current.notificationId);

      final int? nextId = current.generatedNextNotificationId;

      if (nextId == null) {
        break;
      }

      current = _findTaskById(nextId);
    }
  }

  TaskModel? _findTaskById(int id) {
    for (final TaskModel task in taskList) {
      if (task.notificationId == id) {
        return task;
      }
    }

    return null;
  }

  List<TaskModel> _capturedSeriesTasks() {
    final List<TaskModel> result = [];

    for (final int id in linkedSeriesIds) {
      final TaskModel? task = _findTaskById(id);

      if (task != null) {
        result.add(task);
      }
    }

    return result;
  }

  // ============================================================
  // DATE/TIME
  // ============================================================

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  TimeOfDay _defaultNewTaskTime() {
    final DateTime future = DateTime.now().add(const Duration(hours: 1));

    return TimeOfDay(hour: future.hour, minute: future.minute);
  }

  TimeOfDay _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        final List<String> pieces = parts[0].split(':');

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

      return TimeOfDay(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      );
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  DateTime _combineDateAndTime(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  DateTime _taskDueDateTime(TaskModel task) {
    return _combineDateAndTime(task.date, _parseTime(task.time));
  }

  bool _sameDueDateTime(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day &&
        first.hour == second.hour &&
        first.minute == second.minute;
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  // ============================================================
  // NEXT RECURRING DATE
  // ============================================================

  DateTime _nextRecurringDate(DateTime date, String repeatType) {
    if (repeatType == 'Daily') {
      return DateTime(date.year, date.month, date.day + 1);
    }

    if (repeatType == 'Weekly') {
      return DateTime(date.year, date.month, date.day + 7);
    }

    if (repeatType == 'Monthly') {
      int year = date.year;

      int month = date.month + 1;

      if (month > 12) {
        month = 1;

        year++;
      }

      final int lastDay = DateTime(year, month + 1, 0).day;

      return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
    }

    return date;
  }

  // ============================================================
  // PICKERS
  // ============================================================

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100, 12, 31),
    );

    if (picked == null) {
      return;
    }

    setState(() {
      selectedDate = _dateOnly(picked);
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: selectedTime,
    );

    if (picked == null) {
      return;
    }

    setState(() {
      selectedTime = picked;
    });
  }

  // ============================================================
  // VALIDATION
  // ============================================================

  bool _validateDueDateTime() {
    final DateTime due = _combineDateAndTime(selectedDate, selectedTime);

    if (editingTask == null) {
      if (!due.isAfter(DateTime.now())) {
        _showMessage('Please select a future date and time.');

        return false;
      }

      return true;
    }

    if (originalDueDateTime != null &&
        _sameDueDateTime(due, originalDueDateTime!)) {
      return true;
    }

    if (!due.isAfter(DateTime.now())) {
      _showMessage('The new due date and time must be in the future.');

      return false;
    }

    return true;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // UPDATE ONE
  // ============================================================

  void _updateSingleTask(TaskModel task, String title, String description) {
    task.title = title;

    task.description = description;

    task.category = category;

    task.priority = priority;

    task.date = selectedDate;

    task.time = selectedTime.format(context);

    if (!_lockRepeatForSingleOccurrence) {
      task.repeat = repeat;
    }
  }

  // ============================================================
  // UPDATE SERIES
  // ============================================================

  Future<void> _updateSeries(String title, String description) async {
    if (editingTask == null) {
      return;
    }

    final String formattedTime = selectedTime.format(context);

    List<TaskModel> series = _capturedSeriesTasks();

    if (series.isEmpty) {
      series = [editingTask!];
    }

    for (final TaskModel task in series) {
      await NotificationService.cancelNotification(task.notificationId);
    }

    if (repeat == 'None') {
      final TaskModel first = series.first;

      first.title = title;

      first.description = description;

      first.category = category;

      first.priority = priority;

      first.date = selectedDate;

      first.time = formattedTime;

      first.repeat = 'None';

      first.generatedNextNotificationId = null;

      if (series.length > 1) {
        final Set<int> removeIds = series
            .skip(1)
            .map((task) => task.notificationId)
            .toSet();

        taskList.removeWhere((task) => removeIds.contains(task.notificationId));
      }

      return;
    }

    DateTime date = selectedDate;

    for (int index = 0; index < series.length; index++) {
      final TaskModel current = series[index];

      if (index > 0) {
        date = _nextRecurringDate(date, repeat);
      }

      current.title = title;

      current.description = description;

      current.category = category;

      current.priority = priority;

      current.repeat = repeat;

      current.time = formattedTime;

      current.date = date;

      current.generatedNextNotificationId = index < series.length - 1
          ? series[index + 1].notificationId
          : null;
    }
  }

  // ============================================================
  // REMINDER
  // ============================================================

  Future<void> _rescheduleTask(TaskModel task) async {
    await NotificationService.cancelNotification(task.notificationId);

    if (task.completed) {
      return;
    }

    final DateTime due = _taskDueDateTime(task);

    if (due.isAfter(DateTime.now())) {
      await NotificationService.scheduleTaskReminder(
        id: task.notificationId,
        title: task.title,
        description: task.description,
        scheduledDateTime: due,
      );
    }
  }

  Future<void> _rescheduleLinkedSeries() async {
    if (editingTask == null) {
      return;
    }

    final Set<int> visited = {};

    TaskModel? current = editingTask;

    while (current != null) {
      if (visited.contains(current.notificationId)) {
        break;
      }

      visited.add(current.notificationId);

      await _rescheduleTask(current);

      final int? nextId = current.generatedNextNotificationId;

      if (nextId == null) {
        break;
      }

      current = _findTaskById(nextId);
    }
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<void> _saveTask() async {
    if (saving) {
      return;
    }

    final String title = titleController.text.trim();

    final String description = descriptionController.text.trim();

    if (title.isEmpty) {
      _showMessage('Please enter a task title.');

      return;
    }

    if (!_validateDueDateTime()) {
      return;
    }

    setState(() {
      saving = true;
    });

    if (editingTask == null) {
      final TaskModel newTask = TaskModel(
        title: title,
        description: description,
        category: category,
        date: selectedDate,
        time: selectedTime.format(context),
        priority: priority,
        repeat: repeat,
        completed: false,
        pinned: false,
      );

      taskList.add(newTask);

      await TaskStorage.saveTasks();

      await _rescheduleTask(newTask);
    } else if (editFutureOccurrences) {
      await _updateSeries(title, description);

      await TaskStorage.saveTasks();

      await _rescheduleLinkedSeries();
    } else {
      final TaskModel current = editingTask!;

      _updateSingleTask(current, title, description);

      await TaskStorage.saveTasks();

      await _rescheduleTask(current);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      saving = false;
    });

    Navigator.pop(context, true);
  }

  // ============================================================
  // UI HELPERS
  // ============================================================

  Widget _categoryChip(String value) {
    return ChoiceChip(
      avatar: const Icon(Icons.label_outline, size: 17),
      label: Text(value),
      selected: category == value,
      onSelected: (_) {
        setState(() {
          category = value;
        });
      },
    );
  }

  Widget _repeatChip(String value) {
    return ChoiceChip(
      label: Text(value),
      selected: repeat == value,
      onSelected: _lockRepeatForSingleOccurrence
          ? null
          : (_) {
              setState(() {
                repeat = value;
              });
            },
    );
  }

  Widget _priorityChip(String value) {
    return ChoiceChip(
      label: Text(value),
      selected: priority == value,
      onSelected: (_) {
        setState(() {
          priority = value;
        });
      },
    );
  }

  Widget _pickerTile({
    required String title,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(value),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    titleController.dispose();

    descriptionController.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final bool isEditing = editingTask != null;

    final bool isDuplicating = duplicateSource != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isDuplicating
              ? 'Duplicate Task'
              : editFutureOccurrences
              ? 'Edit Recurring Series'
              : isEditing
              ? 'Edit Task'
              : 'Add Task',
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          const Text(
            'Task Title',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          TextField(
            controller: titleController,
            decoration: const InputDecoration(
              hintText: 'Enter task title',
              prefixIcon: Icon(Icons.title),
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Description',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          TextField(
            controller: descriptionController,
            minLines: 3,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'Add task details...'),
          ),

          const SizedBox(height: 20),

          const Text(
            'Due Date & Time',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          _pickerTile(
            title: 'Due Date',
            value: _formatDate(selectedDate),
            icon: Icons.calendar_month_outlined,
            onTap: _pickDate,
          ),

          const SizedBox(height: 8),

          _pickerTile(
            title: 'Due Time',
            value: selectedTime.format(context),
            icon: Icons.schedule_outlined,
            onTap: _pickTime,
          ),

          const SizedBox(height: 22),

          const Text('Repeat', style: TextStyle(fontWeight: FontWeight.bold)),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: repeatOptions.map(_repeatChip).toList(),
          ),

          const SizedBox(height: 22),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Category',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),

              TextButton.icon(
                onPressed: _manageCategories,
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Manage'),
              ),
            ],
          ),

          const SizedBox(height: 6),

          if (!categoriesLoaded)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map(_categoryChip).toList(),
            ),

          const SizedBox(height: 22),

          const Text('Priority', style: TextStyle(fontWeight: FontWeight.bold)),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _priorityChip('Low'),
              _priorityChip('Medium'),
              _priorityChip('High'),
            ],
          ),

          const SizedBox(height: 30),

          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: saving ? null : _saveTask,
              icon: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      isDuplicating
                          ? Icons.copy_outlined
                          : isEditing
                          ? Icons.save_outlined
                          : Icons.add_task,
                    ),
              label: Text(
                saving
                    ? 'Saving...'
                    : isDuplicating
                    ? 'Create Duplicate'
                    : editFutureOccurrences
                    ? 'Update This & Future'
                    : isEditing
                    ? 'Update Task'
                    : 'Create Task',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
