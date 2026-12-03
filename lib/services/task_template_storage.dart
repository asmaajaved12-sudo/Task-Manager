import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class TaskTemplate {
  final String id;
  final String name;
  final String title;
  final String description;
  final String category;
  final String priority;
  final String repeat;

  const TaskTemplate({
    required this.id,
    required this.name,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.repeat,
  });

  TaskTemplate copyWith({
    String? id,
    String? name,
    String? title,
    String? description,
    String? category,
    String? priority,
    String? repeat,
  }) {
    return TaskTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      repeat: repeat ?? this.repeat,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'title': title,
      'description': description,
      'category': category,
      'priority': priority,
      'repeat': repeat,
    };
  }

  factory TaskTemplate.fromJson(Map<String, dynamic> json) {
    String priority = json['priority']?.toString() ?? 'Medium';

    if (!const ['High', 'Medium', 'Low'].contains(priority)) {
      priority = 'Medium';
    }

    String repeat = json['repeat']?.toString() ?? 'None';

    if (!const ['None', 'Daily', 'Weekly', 'Monthly'].contains(repeat)) {
      repeat = 'None';
    }

    return TaskTemplate(
      id:
          json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: json['name']?.toString() ?? 'Template',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Personal',
      priority: priority,
      repeat: repeat,
    );
  }
}

class TaskTemplateStorage {
  static const String _storageKey = 'taskTemplates';

  static Future<List<TaskTemplate>> getTemplates() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> values = prefs.getStringList(_storageKey) ?? [];

    final List<TaskTemplate> templates = [];

    for (final String value in values) {
      try {
        final dynamic decoded = jsonDecode(value);

        if (decoded is Map) {
          templates.add(
            TaskTemplate.fromJson(Map<String, dynamic>.from(decoded)),
          );
        }
      } catch (_) {}
    }

    templates.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );

    return templates;
  }

  static Future<void> _save(List<TaskTemplate> templates) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      _storageKey,
      templates.map((template) => jsonEncode(template.toJson())).toList(),
    );
  }

  static Future<void> saveTemplate(TaskTemplate template) async {
    final List<TaskTemplate> templates = await getTemplates();

    final int index = templates.indexWhere((item) => item.id == template.id);

    if (index >= 0) {
      templates[index] = template;
    } else {
      templates.add(template);
    }

    await _save(templates);
  }

  static Future<void> deleteTemplate(String id) async {
    final List<TaskTemplate> templates = await getTemplates();

    templates.removeWhere((template) => template.id == id);

    await _save(templates);
  }

  static Future<void> replaceAll(List<TaskTemplate> templates) async {
    await _save(List<TaskTemplate>.from(templates));
  }

  static Future<void> clearAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_storageKey);
  }
}
