import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_archive_storage.dart';
import '../services/task_checklist_storage.dart';

class OrphanChecklistRecoveryScreen extends StatefulWidget {
  const OrphanChecklistRecoveryScreen({super.key});

  @override
  State<OrphanChecklistRecoveryScreen> createState() =>
      _OrphanChecklistRecoveryScreenState();
}

class _OrphanChecklistRecoveryScreenState
    extends State<OrphanChecklistRecoveryScreen> {
  bool loading = true;
  bool working = false;

  Map<int, List<TaskChecklistItem>> allChecklists = {};

  List<ArchivedTaskEntry> archive = [];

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
    final Map<int, List<TaskChecklistItem>> checklists =
        await TaskChecklistStorage.getAllChecklists();

    final List<ArchivedTaskEntry> archived =
        await TaskArchiveStorage.getArchivedTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      allChecklists = checklists;
      archive = archived;
      loading = false;
    });
  }

  // ============================================================
  // ACTIVE TASK IDS
  // ============================================================

  Set<int> get activeTaskIds {
    return taskList.map((task) => task.notificationId).toSet();
  }

  // ============================================================
  // ORPHAN CHECKLISTS
  // ============================================================

  List<MapEntry<int, List<TaskChecklistItem>>> get orphanChecklists {
    final Set<int> activeIds = activeTaskIds;

    final List<MapEntry<int, List<TaskChecklistItem>>> result = allChecklists
        .entries
        .where((entry) {
          return !activeIds.contains(entry.key);
        })
        .toList();

    result.sort((first, second) {
      return first.key.compareTo(second.key);
    });

    return result;
  }

  // ============================================================
  // ARCHIVE MATCH
  // ============================================================

  ArchivedTaskEntry? _archiveMatch(int taskId) {
    for (final ArchivedTaskEntry entry in archive) {
      if (entry.task.notificationId == taskId) {
        return entry;
      }
    }

    return null;
  }

  // ============================================================
  // TARGET TASK PICKER
  // ============================================================

  Future<TaskModel?> _selectTargetTask(int orphanTaskId) async {
    if (taskList.isEmpty) {
      _message('No active tasks are available.');

      return null;
    }

    final List<TaskModel> tasks = List<TaskModel>.from(taskList);

    tasks.sort((first, second) {
      if (first.completed != second.completed) {
        return first.completed ? 1 : -1;
      }

      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      return first.title.toLowerCase().compareTo(second.title.toLowerCase());
    });

    return showModalBottomSheet<TaskModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose Recovery Task',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'Checklist stored under orphan task ID $orphanTaskId will be attached to the task you select.',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(),

                Expanded(
                  child: ListView.builder(
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final TaskModel task = tasks[index];

                      final List<TaskChecklistItem> checklist =
                          allChecklists[task.notificationId] ?? const [];

                      final int completed = checklist.where((item) {
                        return item.completed;
                      }).length;

                      return ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            checklist.isEmpty
                                ? Icons.playlist_add_outlined
                                : Icons.checklist_outlined,
                          ),
                        ),

                        title: Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        subtitle: Text(
                          checklist.isEmpty
                              ? '${task.category} • No checklist'
                              : '${task.category} • $completed/${checklist.length} completed',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        trailing: const Icon(Icons.chevron_right),

                        onTap: () {
                          Navigator.pop(sheetContext, task);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // RECOVERY MODE
  // ============================================================

  Future<_ChecklistRecoveryMode?> _selectRecoveryMode({
    required TaskModel target,
    required List<TaskChecklistItem> targetChecklist,
  }) async {
    if (targetChecklist.isEmpty) {
      return _ChecklistRecoveryMode.replace;
    }

    return showModalBottomSheet<_ChecklistRecoveryMode>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Target Has a Checklist',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '"${target.title}" already has ${targetChecklist.length} checklist items.',
                ),
              ),

              ListTile(
                leading: const Icon(Icons.playlist_add_outlined),
                title: const Text('Append Items'),
                subtitle: const Text(
                  'Keep the existing checklist and add the recovered items below it.',
                ),
                onTap: () {
                  Navigator.pop(sheetContext, _ChecklistRecoveryMode.append);
                },
              ),

              ListTile(
                leading: const Icon(Icons.find_replace_outlined),
                title: const Text('Replace Checklist'),
                subtitle: const Text(
                  'Remove the existing checklist and replace it with the recovered checklist.',
                ),
                onTap: () {
                  Navigator.pop(sheetContext, _ChecklistRecoveryMode.replace);
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // SAFE APPEND
  // ============================================================

  List<TaskChecklistItem> _appendSafely(
    List<TaskChecklistItem> existing,
    List<TaskChecklistItem> recovered,
  ) {
    final List<TaskChecklistItem> result = List<TaskChecklistItem>.from(
      existing,
    );

    final Set<String> usedIds = result.map((item) => item.id).toSet();

    int counter = 0;

    for (final TaskChecklistItem item in recovered) {
      String id = item.id.trim();

      if (id.isEmpty || usedIds.contains(id)) {
        do {
          id = 'recovered_${DateTime.now().microsecondsSinceEpoch}_$counter';

          counter++;
        } while (usedIds.contains(id));
      }

      usedIds.add(id);

      result.add(
        TaskChecklistItem(id: id, text: item.text, completed: item.completed),
      );
    }

    return result;
  }

  // ============================================================
  // SAFE REPLACE
  // ============================================================

  List<TaskChecklistItem> _safeCopy(List<TaskChecklistItem> source) {
    final List<TaskChecklistItem> result = [];

    final Set<String> usedIds = {};

    int counter = 0;

    for (final TaskChecklistItem item in source) {
      String id = item.id.trim();

      if (id.isEmpty || usedIds.contains(id)) {
        do {
          id = 'recovered_${DateTime.now().microsecondsSinceEpoch}_$counter';

          counter++;
        } while (usedIds.contains(id));
      }

      usedIds.add(id);

      result.add(
        TaskChecklistItem(id: id, text: item.text, completed: item.completed),
      );
    }

    return result;
  }

  // ============================================================
  // RECOVER
  // ============================================================

  Future<void> _recover({
    required int orphanTaskId,
    required List<TaskChecklistItem> orphanItems,
  }) async {
    if (working) {
      return;
    }

    if (orphanItems.isEmpty) {
      _message('This orphan checklist is empty.');

      return;
    }

    final TaskModel? target = await _selectTargetTask(orphanTaskId);

    if (target == null) {
      return;
    }

    final List<TaskChecklistItem> targetChecklist =
        List<TaskChecklistItem>.from(
          allChecklists[target.notificationId] ?? const [],
        );

    final _ChecklistRecoveryMode? mode = await _selectRecoveryMode(
      target: target,
      targetChecklist: targetChecklist,
    );

    if (mode == null) {
      return;
    }

    if (!mounted) {
      return;
    }

    final bool replacing =
        mode == _ChecklistRecoveryMode.replace && targetChecklist.isNotEmpty;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.settings_backup_restore_outlined),

          title: const Text('Recover Checklist?'),

          content: Text(
            replacing
                ? 'The current checklist on "${target.title}" will be replaced by ${orphanItems.length} recovered items.\n\n'
                      'The orphan checklist will only be removed after the target checklist saves successfully.'
                : targetChecklist.isNotEmpty
                ? '${orphanItems.length} recovered items will be appended to "${target.title}".\n\n'
                      'The orphan checklist will only be removed after the target checklist saves successfully.'
                : '${orphanItems.length} checklist items will be attached to "${target.title}".\n\n'
                      'The orphan checklist will only be removed after the target checklist saves successfully.',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.restore),
              label: const Text('Recover'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      working = true;
    });

    bool destinationSaved = false;
    bool orphanDeleted = false;

    try {
      final List<TaskChecklistItem> finalChecklist;

      if (mode == _ChecklistRecoveryMode.append) {
        finalChecklist = _appendSafely(targetChecklist, orphanItems);
      } else {
        finalChecklist = _safeCopy(orphanItems);
      }

      // ========================================================
      // SAVE DESTINATION FIRST
      // ========================================================

      await TaskChecklistStorage.saveChecklist(
        target.notificationId,
        finalChecklist,
      );

      destinationSaved = true;

      // ========================================================
      // DELETE ORPHAN ONLY AFTER SAVE
      // ========================================================

      if (target.notificationId != orphanTaskId) {
        await TaskChecklistStorage.deleteChecklist(orphanTaskId);

        orphanDeleted = true;
      }

      await _load();

      if (!mounted) {
        return;
      }

      _message('Checklist recovered to "${target.title}".');
    } catch (_) {
      await _load();

      if (!mounted) {
        return;
      }

      if (destinationSaved && !orphanDeleted) {
        _message(
          'Recovered checklist was saved to the target task, but the old orphan record could not be removed. No checklist data was lost.',
        );
      } else {
        _message(
          'Recovery failed. Original orphan checklist was kept unchanged.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          working = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE ORPHAN
  // ============================================================

  Future<void> _deleteOrphan(int taskId) async {
    if (working) {
      return;
    }

    final List<TaskChecklistItem> items = allChecklists[taskId] ?? const [];

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),

          title: const Text('Delete Orphan Checklist?'),

          content: Text(
            'Permanently delete ${items.length} checklist ${items.length == 1 ? 'item' : 'items'} stored under orphan task ID $taskId?\n\n'
            'This cannot be undone.',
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
              child: const Text('Delete Permanently'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      working = true;
    });

    try {
      await TaskChecklistStorage.deleteChecklist(taskId);

      await _load();

      if (!mounted) {
        return;
      }

      _message('Orphan checklist deleted.');
    } catch (_) {
      if (mounted) {
        _message('Orphan checklist could not be deleted.');
      }
    } finally {
      if (mounted) {
        setState(() {
          working = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _message(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // ITEM PREVIEW
  // ============================================================

  Widget _itemPreview(TaskChecklistItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            item.completed
                ? Icons.check_box_outlined
                : Icons.check_box_outline_blank,
            size: 16,
            color: item.completed ? Colors.green : Colors.grey,
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Text(
              item.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.3,
                color: item.completed ? Colors.grey : null,
                decoration: item.completed ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ORPHAN CARD
  // ============================================================

  Widget _orphanCard(int taskId, List<TaskChecklistItem> items) {
    final int completed = items.where((item) {
      return item.completed;
    }).length;

    final ArchivedTaskEntry? archived = _archiveMatch(taskId);

    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==================================================
            // HEADER
            // ==================================================
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.playlist_remove_outlined)),

                const SizedBox(width: 11),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Orphan Task ID $taskId',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),

                      const SizedBox(height: 2),

                      Text(
                        '$completed/${items.length} completed',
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

            // ==================================================
            // ARCHIVE MATCH
            // ==================================================
            if (archived != null) ...[
              const SizedBox(height: 11),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.archive_outlined,
                      size: 17,
                      color: Colors.orange,
                    ),

                    const SizedBox(width: 7),

                    Expanded(
                      child: Text(
                        'This task ID also exists in Archive: "${archived.task.title}"',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // ==================================================
            // PROGRESS
            // ==================================================
            LinearProgressIndicator(
              value: items.isEmpty ? 0 : completed / items.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(20),
            ),

            const SizedBox(height: 12),

            // ==================================================
            // PREVIEW ITEMS
            // ==================================================
            ...items.take(4).map(_itemPreview),

            if (items.length > 4)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '+${items.length - 4} more items',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            const SizedBox(height: 13),

            // ==================================================
            // ACTIONS
            // ==================================================
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: working
                        ? null
                        : () {
                            _recover(orphanTaskId: taskId, orphanItems: items);
                          },
                    icon: const Icon(Icons.restore),
                    label: const Text('Recover'),
                  ),
                ),

                const SizedBox(width: 8),

                IconButton.outlined(
                  tooltip: 'Delete Permanently',
                  onPressed: working
                      ? null
                      : () {
                          _deleteOrphan(taskId);
                        },
                  icon: const Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.red,
                  ),
                ),
              ],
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
    final List<MapEntry<int, List<TaskChecklistItem>>> orphans =
        orphanChecklists;

    int totalItems = 0;

    for (final MapEntry<int, List<TaskChecklistItem>> entry in orphans) {
      totalItems += entry.value.length;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Checklist Recovery',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: working ? null : _load,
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
                  // INFO
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.settings_backup_restore_outlined, size: 29),

                        SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            'Nothing is changed automatically. Choose Recover to attach an orphan checklist to an active task. If the target already has a checklist, you can append or replace it.',
                            style: TextStyle(fontSize: 11, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ============================================
                  // SUMMARY
                  // ============================================
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '${orphans.length}',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const Text(
                                'Orphan Checklists',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Container(
                          width: 1,
                          height: 35,
                          color: Theme.of(context).dividerColor,
                        ),

                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '$totalItems',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const Text(
                                'Stored Items',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Orphan Data',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${orphans.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 9),

                  // ============================================
                  // EMPTY
                  // ============================================
                  if (orphans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Column(
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 70,
                            color: Colors.green,
                          ),

                          SizedBox(height: 12),

                          Text(
                            'No Orphan Checklists',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 5),

                          Text(
                            'Every stored checklist currently belongs to an active task.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  // ============================================
                  // LIST
                  // ============================================
                  else
                    ...orphans.map((entry) {
                      return _orphanCard(entry.key, entry.value);
                    }),

                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 19,
                          color: Colors.blue,
                        ),

                        SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            'Recovery saves the destination checklist first. The orphan record is deleted only after that save succeeds. If deletion fails, both copies remain so checklist data is not lost.',
                            style: TextStyle(fontSize: 10, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ============================================================
// RECOVERY MODE
// ============================================================

enum _ChecklistRecoveryMode { append, replace }
