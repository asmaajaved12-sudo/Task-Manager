class TaskModel {
  String title;
  String description;
  String category;
  DateTime date;
  String time;
  String priority;

  bool completed;
  DateTime? completedAt;

  int notificationId;

  // None / Daily / Weekly / Monthly
  String repeat;

  // Recurring chain
  int? generatedNextNotificationId;

  // NEW
  bool pinned;

  TaskModel({
    required this.title,
    required this.description,
    required this.category,
    required this.date,
    required this.time,
    required this.priority,
    this.completed = false,
    this.completedAt,
    int? notificationId,
    this.repeat = 'None',
    this.generatedNextNotificationId,
    this.pinned = false,
  }) : notificationId = notificationId ?? _generateNotificationId();

  // ============================================================
  // NOTIFICATION ID
  // ============================================================

  static int _generateNotificationId() {
    return DateTime.now().microsecondsSinceEpoch.remainder(899999999) + 1;
  }

  // ============================================================
  // JSON
  // ============================================================

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'category': category,
      'date': date.toIso8601String(),
      'time': time,
      'priority': priority,
      'completed': completed,
      'completedAt': completedAt?.toIso8601String(),
      'notificationId': notificationId,
      'repeat': repeat,
      'generatedNextNotificationId': generatedNextNotificationId,
      'pinned': pinned,
    };
  }

  // ============================================================
  // FROM JSON
  // ============================================================

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    DateTime? savedCompletedAt;

    final dynamic completedAtValue = json['completedAt'];

    if (completedAtValue != null &&
        completedAtValue.toString().trim().isNotEmpty) {
      savedCompletedAt = DateTime.tryParse(completedAtValue.toString());
    }

    String savedRepeat = json['repeat']?.toString() ?? 'None';

    const List<String> validRepeatOptions = [
      'None',
      'Daily',
      'Weekly',
      'Monthly',
    ];

    if (!validRepeatOptions.contains(savedRepeat)) {
      savedRepeat = 'None';
    }

    return TaskModel(
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? 'Study',
      date: DateTime.parse(json['date']),
      time: json['time'] ?? '',
      priority: json['priority'] ?? 'High',
      completed: json['completed'] ?? false,
      completedAt: savedCompletedAt,
      notificationId: json['notificationId'],
      repeat: savedRepeat,
      generatedNextNotificationId: json['generatedNextNotificationId'],

      // Old tasks automatically false
      pinned: json['pinned'] ?? false,
    );
  }
}

// ============================================================
// GLOBAL TASK LIST
// ============================================================

List<TaskModel> taskList = [];
