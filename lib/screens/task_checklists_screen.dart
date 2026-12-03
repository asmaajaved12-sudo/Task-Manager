import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_checklist_storage.dart';

class TaskChecklistsScreen extends StatefulWidget {
  const TaskChecklistsScreen({super.key});

  @override
  State<TaskChecklistsScreen> createState() => _TaskChecklistsScreenState();
}

class _TaskChecklistsScreenState extends State<TaskChecklistsScreen> {
  final TextEditingController searchController = TextEditingController();

  bool loading = true;

  String searchText = '';

  bool onlyWithChecklist = false;

  Map<int, List<TaskChecklistItem>> allChecklists = {};

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final Map<int, List<TaskChecklistItem>> loaded =
        await TaskChecklistStorage.getAllChecklists();

    if (!mounted) {
      return;
    }

    setState(() {
      allChecklists = loaded;
      loading = false;
    });

    // IMPORTANT:
    // No automatic cleanup here.
    //
    // Previously a screen-level cleanup could become dangerous
    // if taskList had not finished loading yet.
  }

  // ============================================================
  // ACTIVE TASK IDS
  // ============================================================

  Set<int> get activeTaskIds {
    return taskList.map((task) => task.notificationId).toSet();
  }

  // ============================================================
  // ORPHAN COUNT
  // ============================================================

  int get orphanChecklistCount {
    final Set<int> ids = activeTaskIds;

    return allChecklists.keys.where((id) {
      return !ids.contains(id);
    }).length;
  }

  // ============================================================
  // TASK CHECKLIST COUNT
  // ============================================================

  int get taskWithChecklistCount {
    return taskList.where((task) {
      return (allChecklists[task.notificationId] ?? const <TaskChecklistItem>[])
          .isNotEmpty;
    }).length;
  }

  // ============================================================
  // TOTAL ITEMS
  // ============================================================

  int get totalChecklistItems {
    int total = 0;

    for (final TaskModel task in taskList) {
      total +=
          (allChecklists[task.notificationId] ?? const <TaskChecklistItem>[])
              .length;
    }

    return total;
  }

  // ============================================================
  // COMPLETED ITEMS
  // ============================================================

  int get completedChecklistItems {
    int total = 0;

    for (final TaskModel task in taskList) {
      final List<TaskChecklistItem> items =
          allChecklists[task.notificationId] ?? const [];

      total += items.where((item) {
        return item.completed;
      }).length;
    }

    return total;
  }

  // ============================================================
  // FILTER TASKS
  // ============================================================

  List<TaskModel> get filteredTasks {
    final String query = searchText.trim().toLowerCase();

    final List<TaskModel> result = taskList.where((task) {
      final List<TaskChecklistItem> items =
          allChecklists[task.notificationId] ?? const [];

      if (onlyWithChecklist && items.isEmpty) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      final bool taskMatches =
          task.title.toLowerCase().contains(query) ||
          task.description.toLowerCase().contains(query) ||
          task.category.toLowerCase().contains(query);

      if (taskMatches) {
        return true;
      }

      return items.any((item) {
        return item.text.toLowerCase().contains(query);
      });
    }).toList();

    result.sort((first, second) {
      final int firstCount =
          (allChecklists[first.notificationId] ?? const <TaskChecklistItem>[])
              .length;

      final int secondCount =
          (allChecklists[second.notificationId] ?? const <TaskChecklistItem>[])
              .length;

      if ((firstCount > 0) != (secondCount > 0)) {
        return firstCount > 0 ? -1 : 1;
      }

      if (first.completed != second.completed) {
        return first.completed ? 1 : -1;
      }

      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      return first.title.toLowerCase().compareTo(second.title.toLowerCase());
    });

    return result;
  }

  // ============================================================
  // OPEN EDITOR
  // ============================================================

  Future<void> _openEditor(TaskModel task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskChecklistEditorScreen(task: task)),
    );

    await _load();
  }

  // ============================================================
  // TASK CARD
  // ============================================================

  Widget _taskCard(TaskModel task) {
    final List<TaskChecklistItem> items =
        allChecklists[task.notificationId] ?? const [];

    final int completed = items.where((item) {
      return item.completed;
    }).length;

    final double progress = items.isEmpty ? 0 : completed / items.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _openEditor(task);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                child: Icon(
                  items.isEmpty
                      ? Icons.playlist_add_outlined
                      : completed == items.length
                      ? Icons.playlist_add_check_circle_outlined
                      : Icons.checklist_outlined,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: task.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),

                        if (task.pinned)
                          const Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Icon(Icons.push_pin, size: 14),
                          ),
                      ],
                    ),

                    const SizedBox(height: 3),

                    Text(
                      '${task.category} â€¢ ${task.priority}',
                      style: const TextStyle(color: Colors.grey, fontSize: 10),
                    ),

                    const SizedBox(height: 8),

                    if (items.isEmpty)
                      const Text(
                        'No checklist yet',
                        style: TextStyle(color: Colors.grey, fontSize: 10),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),

                          const SizedBox(width: 9),

                          Text(
                            '$completed/${items.length}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 7),

                      Text(
                        items.first.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: items.first.completed ? Colors.grey : null,
                          fontSize: 10,
                          decoration: items.first.completed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 6),

              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<TaskModel> tasks = filteredTasks;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Task Checklists',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  // ============================================
                  // SUMMARY
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.checklist_outlined, size: 32),

                        const SizedBox(width: 11),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$taskWithChecklistCount ${taskWithChecklistCount == 1 ? 'task has' : 'tasks have'} checklists',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                '$completedChecklistItems of $totalChecklistItems checklist items completed',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ============================================
                  // ORPHAN WARNING
                  // ============================================
                  if (orphanChecklistCount > 0) ...[
                    const SizedBox(height: 9),

                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.warning_amber_outlined,
                            size: 18,
                            color: Colors.orange,
                          ),

                          const SizedBox(width: 8),

                          Expanded(
                            child: Text(
                              '$orphanChecklistCount orphan ${orphanChecklistCount == 1 ? 'checklist exists' : 'checklists exist'}. They are preserved and are not cleaned automatically. Use Data Health Check to recover them safely.',
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // ============================================
                  // SEARCH
                  // ============================================
                  TextField(
                    controller: searchController,
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search tasks or checklist items...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: searchText.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                searchController.clear();

                                setState(() {
                                  searchText = '';
                                });
                              },
                              icon: const Icon(Icons.close),
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 9),

                  SwitchListTile(
                    value: onlyWithChecklist,
                    title: const Text('Only tasks with checklists'),
                    secondary: const Icon(Icons.filter_alt_outlined),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    tileColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    onChanged: (value) {
                      setState(() {
                        onlyWithChecklist = value;
                      });
                    },
                  ),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tasks',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${tasks.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 9),

                  if (tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 55),
                      child: Column(
                        children: [
                          Icon(
                            Icons.playlist_add_check_outlined,
                            size: 65,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No Matching Tasks',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...tasks.map(_taskCard),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }
}

// ============================================================
// PUBLIC CHECKLIST EDITOR
// ============================================================
//
// IMPORTANT:
// This class is intentionally PUBLIC.
//
// Other screens can safely use:
//
// TaskChecklistEditorScreen(
//   task: task,
// )
//
// ============================================================

class TaskChecklistEditorScreen extends StatefulWidget {
  final TaskModel task;

  const TaskChecklistEditorScreen({super.key, required this.task});

  @override
  State<TaskChecklistEditorScreen> createState() =>
      _TaskChecklistEditorScreenState();
}

class _TaskChecklistEditorScreenState extends State<TaskChecklistEditorScreen> {
  final TextEditingController addController = TextEditingController();

  final FocusNode addFocusNode = FocusNode();

  bool loading = true;
  bool saving = false;

  List<TaskChecklistItem> items = [];

  static const int maxItems = 100;
  static const int maxItemLength = 250;

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final List<TaskChecklistItem> loaded =
        await TaskChecklistStorage.getChecklist(widget.task.notificationId);

    if (!mounted) {
      return;
    }

    setState(() {
      items = loaded;

      loading = false;
    });
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<bool> _save() async {
    if (saving) {
      return false;
    }

    setState(() {
      saving = true;
    });

    try {
      await TaskChecklistStorage.saveChecklist(
        widget.task.notificationId,
        items,
      );

      return true;
    } catch (_) {
      if (mounted) {
        _message('Checklist could not be saved.');
      }

      return false;
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  // ============================================================
  // ADD ITEM
  // ============================================================

  Future<void> _addItem() async {
    final String text = addController.text.trim();

    if (text.isEmpty) {
      return;
    }

    if (items.length >= maxItems) {
      _message('Maximum $maxItems checklist items are allowed.');

      return;
    }

    if (text.length > maxItemLength) {
      _message('Checklist item is too long.');

      return;
    }

    final TaskChecklistItem newItem = TaskChecklistItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_${items.length}',
      text: text,
      completed: false,
    );

    setState(() {
      items.add(newItem);
    });

    addController.clear();

    final bool saved = await _save();

    if (!saved) {
      if (!mounted) {
        return;
      }

      setState(() {
        items.removeWhere((item) => item.id == newItem.id);
      });

      return;
    }

    addFocusNode.requestFocus();
  }

  // ============================================================
  // TOGGLE
  // ============================================================

  Future<void> _toggleItem(int index) async {
    final TaskChecklistItem old = items[index];

    final TaskChecklistItem updated = old.copyWith(completed: !old.completed);

    setState(() {
      items[index] = updated;
    });

    final bool saved = await _save();

    if (!saved && mounted) {
      setState(() {
        items[index] = old;
      });
    }
  }

  // ============================================================
  // EDIT ITEM
  // ============================================================

  Future<void> _editItem(int index) async {
    final TaskChecklistItem old = items[index];

    final TextEditingController controller = TextEditingController(
      text: old.text,
    );

    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Checklist Item'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: maxItemLength,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'Checklist item'),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                final String text = controller.text.trim();

                if (text.isEmpty) {
                  return;
                }

                Navigator.pop(dialogContext, text);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (result == null || result == old.text) {
      return;
    }

    setState(() {
      items[index] = old.copyWith(text: result);
    });

    final bool saved = await _save();

    if (!saved && mounted) {
      setState(() {
        items[index] = old;
      });
    }
  }

  // ============================================================
  // DELETE ITEM
  // ============================================================

  Future<void> _deleteItem(int index) async {
    final TaskChecklistItem item = items[index];

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Item?'),
          content: Text('Delete "${item.text}"?'),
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

    setState(() {
      items.removeAt(index);
    });

    final bool saved = await _save();

    if (!saved && mounted) {
      setState(() {
        items.insert(index, item);
      });
    }
  }

  // ============================================================
  // CLEAR COMPLETED
  // ============================================================

  Future<void> _clearCompleted() async {
    final List<TaskChecklistItem> completed = items.where((item) {
      return item.completed;
    }).toList();

    if (completed.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear Completed Items?'),
          content: Text(
            'Remove ${completed.length} completed checklist ${completed.length == 1 ? 'item' : 'items'}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final List<TaskChecklistItem> oldItems = List<TaskChecklistItem>.from(
      items,
    );

    setState(() {
      items.removeWhere((item) => item.completed);
    });

    final bool saved = await _save();

    if (!saved && mounted) {
      setState(() {
        items = oldItems;
      });
    }
  }

  // ============================================================
  // DELETE WHOLE CHECKLIST
  // ============================================================

  Future<void> _deleteChecklist() async {
    if (items.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          title: const Text('Delete Checklist?'),
          content: const Text(
            'All checklist items for this task will be permanently removed.',
          ),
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

    final List<TaskChecklistItem> backup = List<TaskChecklistItem>.from(items);

    setState(() {
      items.clear();
    });

    try {
      await TaskChecklistStorage.deleteChecklist(widget.task.notificationId);

      if (mounted) {
        _message('Checklist deleted.');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        items = backup;
      });

      _message('Checklist could not be deleted.');
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _message(String text) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ============================================================
  // ITEM CARD
  // ============================================================

  Widget _itemCard(TaskChecklistItem item, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        leading: Checkbox(
          value: item.completed,
          onChanged: saving
              ? null
              : (_) {
                  _toggleItem(index);
                },
        ),

        title: Text(
          item.text,
          style: TextStyle(
            decoration: item.completed ? TextDecoration.lineThrough : null,
            color: item.completed ? Colors.grey : null,
          ),
        ),

        trailing: PopupMenuButton<String>(
          enabled: !saving,
          onSelected: (value) {
            if (value == 'edit') {
              _editItem(index);
            }

            if (value == 'delete') {
              _deleteItem(index);
            }
          },
          itemBuilder: (context) {
            return const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Edit'),
                ),
              ),

              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline, color: Colors.red),
                  title: Text('Delete'),
                ),
              ),
            ];
          },
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final int completed = items.where((item) {
      return item.completed;
    }).length;

    final double progress = items.isEmpty ? 0 : completed / items.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Checklist',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          PopupMenuButton<String>(
            enabled: !loading && !saving,
            onSelected: (value) {
              if (value == 'clearCompleted') {
                _clearCompleted();
              }

              if (value == 'deleteChecklist') {
                _deleteChecklist();
              }
            },
            itemBuilder: (context) {
              return const [
                PopupMenuItem(
                  value: 'clearCompleted',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.cleaning_services_outlined),
                    title: Text('Clear Completed'),
                  ),
                ),

                PopupMenuItem(
                  value: 'deleteChecklist',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline, color: Colors.red),
                    title: Text('Delete Checklist'),
                  ),
                ),
              ];
            },
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                // ==============================================
                // TASK HEADER
                // ==============================================
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.task.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        '${widget.task.category} â€¢ ${widget.task.priority}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),

                      if (items.isNotEmpty) ...[
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 7,
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),

                            const SizedBox(width: 10),

                            Text(
                              '$completed/${items.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                // ==============================================
                // ADD
                // ==============================================
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: addController,
                        focusNode: addFocusNode,
                        maxLength: maxItemLength,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          _addItem();
                        },
                        decoration: InputDecoration(
                          hintText: 'Add checklist item...',
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    SizedBox(
                      width: 52,
                      height: 52,
                      child: FilledButton(
                        onPressed: saving ? null : _addItem,
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // ==============================================
                // ITEMS
                // ==============================================
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Items',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    Text(
                      '${items.length}/$maxItems',
                      style: const TextStyle(color: Colors.grey, fontSize: 10),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 55),
                    child: Column(
                      children: [
                        Icon(
                          Icons.checklist_rtl_outlined,
                          size: 65,
                          color: Colors.grey,
                        ),

                        SizedBox(height: 10),

                        Text(
                          'No Checklist Items',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        SizedBox(height: 5),

                        Text(
                          'Add the first step for this task above.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                else
                  ...List.generate(items.length, (index) {
                    return _itemCard(items[index], index);
                  }),

                const SizedBox(height: 13),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, size: 18, color: Colors.blue),

                      SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          'This editor never performs automatic orphan cleanup. Checklist records are only removed through an explicit user action or an intentional restore operation.',
                          style: TextStyle(fontSize: 10, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    addController.dispose();
    addFocusNode.dispose();

    super.dispose();
  }
}
