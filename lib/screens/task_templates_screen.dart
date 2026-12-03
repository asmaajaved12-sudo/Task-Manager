import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/notification_service.dart';
import '../services/task_storage.dart';
import '../services/task_template_storage.dart';

class TaskTemplatesScreen extends StatefulWidget {
  const TaskTemplatesScreen({super.key});

  @override
  State<TaskTemplatesScreen> createState() => _TaskTemplatesScreenState();
}

class _TaskTemplatesScreenState extends State<TaskTemplatesScreen> {
  bool loading = true;

  List<TaskTemplate> templates = [];

  List<String> categories = List<String>.from(
    CategoryStorage.defaultCategories,
  );

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _load();
  }

  Future<void> _load() async {
    final List<TaskTemplate> loadedTemplates =
        await TaskTemplateStorage.getTemplates();

    final List<String> loadedCategories =
        await CategoryStorage.getAllCategories();

    for (final TaskTemplate template in loadedTemplates) {
      final String value = template.category.trim();

      if (value.isEmpty) {
        continue;
      }

      final bool exists = loadedCategories.any(
        (category) => category.toLowerCase() == value.toLowerCase(),
      );

      if (!exists) {
        loadedCategories.add(value);
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      templates = loadedTemplates;
      categories = loadedCategories;
      loading = false;
    });
  }

  // ============================================================
  // EDITOR
  // ============================================================

  Future<void> _openEditor({TaskTemplate? template}) async {
    final TaskTemplate? result = await Navigator.push<TaskTemplate>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _TemplateEditorScreen(template: template, categories: categories),
      ),
    );

    if (result == null) {
      return;
    }

    await TaskTemplateStorage.saveTemplate(result);

    await _load();

    if (!mounted) {
      return;
    }

    _showMessage(template == null ? 'Template created.' : 'Template updated.');
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteTemplate(TaskTemplate template) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          title: const Text('Delete Template?'),
          content: Text('Delete "${template.name}"?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await TaskTemplateStorage.deleteTemplate(template.id);

    await _load();

    if (!mounted) {
      return;
    }

    _showMessage('"${template.name}" deleted.');
  }

  // ============================================================
  // USE TEMPLATE
  // ============================================================

  Future<void> _useTemplate(TaskTemplate template) async {
    final DateTime now = DateTime.now();

    final DateTime today = DateTime(now.year, now.month, now.day);

    final DateTime? selectedDate = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: DateTime(2100, 12, 31),
    );

    if (selectedDate == null || !mounted) {
      return;
    }

    final DateTime defaultDue = now.add(const Duration(hours: 1));

    final TimeOfDay? selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(defaultDue),
    );

    if (selectedTime == null || !mounted) {
      return;
    }

    final DateTime due = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (!due.isAfter(DateTime.now())) {
      _showMessage('Please choose a future date and time.');

      return;
    }

    final TaskModel task = TaskModel(
      title: template.title,
      description: template.description,
      category: template.category,
      date: DateTime(due.year, due.month, due.day),
      time: selectedTime.format(context),
      priority: template.priority,
      repeat: template.repeat,
      completed: false,
    );

    taskList.add(task);

    await TaskStorage.saveTasks();

    await NotificationService.scheduleTaskReminder(
      id: task.notificationId,
      title: task.title,
      description: task.description,
      scheduledDateTime: due,
    );

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" created from template'),
        action: SnackBarAction(
          label: 'VIEW',
          onPressed: () {
            Navigator.pushNamed(context, '/task-details', arguments: task);
          },
        ),
      ),
    );
  }

  // ============================================================
  // COLORS
  // ============================================================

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
            Icon(icon, size: 12, color: color),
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

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // TEMPLATE CARD
  // ============================================================

  Widget _templateCard(TaskTemplate template) {
    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 8, 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.description_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),

            const SizedBox(width: 11),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    template.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),

                  if (template.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      template.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],

                  const SizedBox(height: 9),

                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      _badge(
                        text: template.category,
                        color: _categoryColor(template.category),
                      ),

                      _badge(
                        text: template.priority,
                        color: _priorityColor(template.priority),
                      ),

                      if (template.repeat != 'None')
                        _badge(
                          text: template.repeat,
                          color: Colors.purple,
                          icon: Icons.repeat,
                        ),
                    ],
                  ),

                  const SizedBox(height: 11),

                  FilledButton.icon(
                    onPressed: () {
                      _useTemplate(template);
                    },
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Use Template'),
                  ),
                ],
              ),
            ),

            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  _openEditor(template: template);
                }

                if (value == 'delete') {
                  _deleteTemplate(template);
                }
              },
              itemBuilder: (context) {
                return const [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 10),
                        Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.red),
                        SizedBox(width: 10),
                        Text('Delete', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Task Templates',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Template',
            onPressed: () {
              _openEditor();
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: templates.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(30),
                      children: [
                        const SizedBox(height: 90),
                        Icon(
                          Icons.description_outlined,
                          size: 70,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No templates yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Save common task setups and create them again with one tap.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () {
                            _openEditor();
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Create First Template'),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: 0.40),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.bolt_outlined),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  '${templates.length} ${templates.length == 1 ? 'template' : 'templates'} ready to use',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        ...templates.map(_templateCard),
                      ],
                    ),
            ),

      floatingActionButton: loading
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                _openEditor();
              },
              icon: const Icon(Icons.add),
              label: const Text('New Template'),
            ),
    );
  }
}

// ============================================================
// TEMPLATE EDITOR
// ============================================================

class _TemplateEditorScreen extends StatefulWidget {
  final TaskTemplate? template;
  final List<String> categories;

  const _TemplateEditorScreen({
    required this.template,
    required this.categories,
  });

  @override
  State<_TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<_TemplateEditorScreen> {
  final TextEditingController nameController = TextEditingController();

  final TextEditingController titleController = TextEditingController();

  final TextEditingController descriptionController = TextEditingController();

  late String category;
  late String priority;
  late String repeat;

  late List<String> categories;

  static const List<String> repeats = ['None', 'Daily', 'Weekly', 'Monthly'];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    categories = List<String>.from(widget.categories);

    final TaskTemplate? template = widget.template;

    if (template != null) {
      nameController.text = template.name;

      titleController.text = template.title;

      descriptionController.text = template.description;

      category = template.category;

      priority = template.priority;

      repeat = template.repeat;

      final bool categoryExists = categories.any(
        (item) => item.toLowerCase() == category.toLowerCase(),
      );

      if (!categoryExists) {
        categories.add(category);
      }
    } else {
      category = categories.isNotEmpty ? categories.first : 'Personal';

      priority = 'Medium';

      repeat = 'None';
    }
  }

  // ============================================================
  // SAVE
  // ============================================================

  void _save() {
    final String name = nameController.text.trim();

    final String title = titleController.text.trim();

    if (name.isEmpty) {
      _message('Please enter template name.');

      return;
    }

    if (title.isEmpty) {
      _message('Please enter task title.');

      return;
    }

    final TaskTemplate result = TaskTemplate(
      id:
          widget.template?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      title: title,
      description: descriptionController.text.trim(),
      category: category,
      priority: priority,
      repeat: repeat,
    );

    Navigator.pop(context, result);
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final bool editing = widget.template != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          editing ? 'Edit Template' : 'New Template',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Template Name',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 7),

          TextField(
            controller: nameController,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Example: Weekly Report',
              prefixIcon: Icon(Icons.bookmark_outline),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Task Title',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 7),

          TextField(
            controller: titleController,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Enter task title',
              prefixIcon: Icon(Icons.title_outlined),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Description',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 7),

          TextField(
            controller: descriptionController,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Optional description',
              alignLabelWithHint: true,
            ),
          ),

          const SizedBox(height: 20),

          const Text('Category', style: TextStyle(fontWeight: FontWeight.bold)),

          const SizedBox(height: 7),

          DropdownButtonFormField<String>(
            initialValue: category,
            isExpanded: true,
            items: categories.map((item) {
              return DropdownMenuItem<String>(value: item, child: Text(item));
            }).toList(),
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                category = value;
              });
            },
          ),

          const SizedBox(height: 20),

          const Text('Priority', style: TextStyle(fontWeight: FontWeight.bold)),

          const SizedBox(height: 7),

          SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(value: 'Low', label: Text('Low')),
              ButtonSegment<String>(value: 'Medium', label: Text('Medium')),
              ButtonSegment<String>(value: 'High', label: Text('High')),
            ],
            selected: {priority},
            onSelectionChanged: (values) {
              setState(() {
                priority = values.first;
              });
            },
          ),

          const SizedBox(height: 20),

          const Text('Repeat', style: TextStyle(fontWeight: FontWeight.bold)),

          const SizedBox(height: 7),

          DropdownButtonFormField<String>(
            initialValue: repeat,
            items: repeats.map((value) {
              return DropdownMenuItem<String>(value: value, child: Text(value));
            }).toList(),
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                repeat = value;
              });
            },
          ),

          const SizedBox(height: 34),

          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _save,
              icon: Icon(
                editing ? Icons.save_outlined : Icons.add_task_outlined,
              ),
              label: Text(
                editing ? 'Save Changes' : 'Create Template',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    titleController.dispose();
    descriptionController.dispose();

    super.dispose();
  }
}
