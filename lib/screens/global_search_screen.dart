import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_archive_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_note_storage.dart';
import '../services/task_template_storage.dart';

import 'archive_screen.dart';
import 'task_checklists_screen.dart';
import 'task_notes_screen.dart';
import 'task_templates_screen.dart';
import 'task_workspace_center_screen.dart';
import 'task_workspace_screen.dart';

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController searchController = TextEditingController();

  bool loading = true;

  String query = '';
  String selectedType = 'All';

  List<TaskTemplate> templates = [];
  List<ArchivedTaskEntry> archive = [];

  Map<int, List<TaskChecklistItem>> checklists = {};
  Map<int, String> notes = {};

  static const List<String> searchTypes = [
    'All',
    'Tasks',
    'Notes',
    'Templates',
    'Archive',
    'Checklists',
  ];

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
    final List<TaskTemplate> loadedTemplates =
        await TaskTemplateStorage.getTemplates();

    final List<ArchivedTaskEntry> loadedArchive =
        await TaskArchiveStorage.getArchivedTasks();

    final Map<int, List<TaskChecklistItem>> loadedChecklists =
        await TaskChecklistStorage.getAllChecklists();

    final Map<int, String> loadedNotes = await TaskNoteStorage.getAllNotes();

    if (!mounted) {
      return;
    }

    setState(() {
      templates = loadedTemplates;
      archive = loadedArchive;
      checklists = loadedChecklists;
      notes = loadedNotes;
      loading = false;
    });
  }

  // ============================================================
  // SEARCH MATCH
  // ============================================================

  bool _matches(String text, String search) {
    return text.toLowerCase().contains(search);
  }

  // ============================================================
  // SEARCH RESULTS
  // ============================================================

  List<_GlobalSearchHit> get results {
    final String search = query.trim().toLowerCase();

    if (search.isEmpty) {
      return [];
    }

    final List<_GlobalSearchHit> result = [];

    // ==========================================================
    // TASKS
    // ==========================================================

    if (selectedType == 'All' || selectedType == 'Tasks') {
      for (final TaskModel task in taskList) {
        if (_matches(task.title, search) ||
            _matches(task.description, search) ||
            _matches(task.category, search) ||
            _matches(task.priority, search) ||
            _matches(task.repeat, search) ||
            _matches(task.time, search)) {
          result.add(
            _GlobalSearchHit(
              kind: _GlobalSearchKind.task,
              title: task.title,
              subtitle:
                  '${task.category} • '
                  '${task.priority} • '
                  '${task.completed ? 'Completed' : 'Pending'}',
              task: task,
            ),
          );
        }
      }
    }

    // ==========================================================
    // NOTES
    // ==========================================================

    if (selectedType == 'All' || selectedType == 'Notes') {
      for (final TaskModel task in taskList) {
        final String note = notes[task.notificationId] ?? '';

        if (note.trim().isEmpty) {
          continue;
        }

        if (_matches(note, search) || _matches(task.title, search)) {
          result.add(
            _GlobalSearchHit(
              kind: _GlobalSearchKind.note,
              title: task.title,
              subtitle: note,
              task: task,
            ),
          );
        }
      }
    }

    // ==========================================================
    // CHECKLISTS
    // ==========================================================

    if (selectedType == 'All' || selectedType == 'Checklists') {
      for (final TaskModel task in taskList) {
        final List<TaskChecklistItem> items =
            checklists[task.notificationId] ?? const [];

        if (items.isEmpty) {
          continue;
        }

        final bool match =
            _matches(task.title, search) ||
            items.any((item) {
              return _matches(item.text, search);
            });

        if (match) {
          final int completed = items.where((item) {
            return item.completed;
          }).length;

          result.add(
            _GlobalSearchHit(
              kind: _GlobalSearchKind.checklist,
              title: task.title,
              subtitle: '$completed/${items.length} checklist items completed',
              task: task,
            ),
          );
        }
      }
    }

    // ==========================================================
    // TEMPLATES
    // ==========================================================

    if (selectedType == 'All' || selectedType == 'Templates') {
      for (final TaskTemplate template in templates) {
        if (_matches(template.name, search) ||
            _matches(template.title, search) ||
            _matches(template.description, search) ||
            _matches(template.category, search) ||
            _matches(template.priority, search) ||
            _matches(template.repeat, search)) {
          result.add(
            _GlobalSearchHit(
              kind: _GlobalSearchKind.template,
              title: template.name,
              subtitle: '${template.title} • ${template.category}',
            ),
          );
        }
      }
    }

    // ==========================================================
    // ARCHIVE
    // ==========================================================

    if (selectedType == 'All' || selectedType == 'Archive') {
      for (final ArchivedTaskEntry entry in archive) {
        final TaskModel task = entry.task;

        final bool taskMatch =
            _matches(task.title, search) ||
            _matches(task.description, search) ||
            _matches(task.category, search) ||
            _matches(task.priority, search);

        final bool checklistMatch = entry.checklist.any((item) {
          return _matches(item.text, search);
        });

        if (taskMatch || checklistMatch) {
          result.add(
            _GlobalSearchHit(
              kind: _GlobalSearchKind.archive,
              title: task.title,
              subtitle: '${task.category} • Archived',
            ),
          );
        }
      }
    }

    return result;
  }

  // ============================================================
  // OPEN WORKSPACE CENTER
  // ============================================================

  Future<void> _openWorkspaceCenter() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskWorkspaceCenterScreen()),
    );

    await _load();
  }

  // ============================================================
  // OPEN NOTES
  // ============================================================

  Future<void> _openTaskNotes() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskNotesScreen()),
    );

    await _load();
  }

  // ============================================================
  // OPEN CHECKLISTS
  // ============================================================

  Future<void> _openTaskChecklists() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskChecklistsScreen()),
    );

    await _load();
  }

  // ============================================================
  // OPEN RESULT
  // ============================================================

  Future<void> _openHit(_GlobalSearchHit hit) async {
    switch (hit.kind) {
      case _GlobalSearchKind.task:
        if (hit.task != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskWorkspaceScreen(task: hit.task!),
            ),
          );
        }

        break;

      case _GlobalSearchKind.note:
        if (hit.task != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskNoteEditorScreen(task: hit.task!),
            ),
          );
        }

        break;

      case _GlobalSearchKind.checklist:
        if (hit.task != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskChecklistEditorScreen(task: hit.task!),
            ),
          );
        }

        break;

      case _GlobalSearchKind.template:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TaskTemplatesScreen()),
        );

        break;

      case _GlobalSearchKind.archive:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ArchiveScreen()),
        );

        break;
    }

    await _load();
  }

  // ============================================================
  // RESULT ICON
  // ============================================================

  IconData _icon(_GlobalSearchKind kind) {
    switch (kind) {
      case _GlobalSearchKind.task:
        return Icons.assignment_outlined;

      case _GlobalSearchKind.note:
        return Icons.sticky_note_2_outlined;

      case _GlobalSearchKind.template:
        return Icons.description_outlined;

      case _GlobalSearchKind.archive:
        return Icons.archive_outlined;

      case _GlobalSearchKind.checklist:
        return Icons.checklist_outlined;
    }
  }

  // ============================================================
  // RESULT TYPE
  // ============================================================

  String _typeName(_GlobalSearchKind kind) {
    switch (kind) {
      case _GlobalSearchKind.task:
        return 'Task';

      case _GlobalSearchKind.note:
        return 'Note';

      case _GlobalSearchKind.template:
        return 'Template';

      case _GlobalSearchKind.archive:
        return 'Archive';

      case _GlobalSearchKind.checklist:
        return 'Checklist';
    }
  }

  // ============================================================
  // TYPE CHIP
  // ============================================================

  Widget _typeChip(String type) {
    return ChoiceChip(
      label: Text(type),

      selected: selectedType == type,

      onSelected: (_) {
        setState(() {
          selectedType = type;
        });
      },
    );
  }

  // ============================================================
  // RESULT CARD
  // ============================================================

  Widget _resultCard(_GlobalSearchHit hit) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(child: Icon(_icon(hit.kind))),

        title: Row(
          children: [
            Expanded(
              child: Text(
                hit.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            const SizedBox(width: 6),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _typeName(hit.kind),
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            hit.subtitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, height: 1.35),
          ),
        ),

        trailing: const Icon(Icons.chevron_right),

        onTap: () {
          _openHit(hit);
        },
      ),
    );
  }

  // ============================================================
  // QUICK ACTION
  // ============================================================

  Widget _quickAction({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22),

              const SizedBox(height: 5),

              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
    final List<_GlobalSearchHit> hits = results;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Global Search',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          // ====================================================
          // WORKSPACE CENTER
          // ====================================================
          IconButton(
            tooltip: 'Workspace Center',
            onPressed: _openWorkspaceCenter,
            icon: const Icon(Icons.dashboard_customize_outlined),
          ),

          // ====================================================
          // TASK NOTES
          // ====================================================
          IconButton(
            tooltip: 'Task Notes',
            onPressed: _openTaskNotes,
            icon: const Icon(Icons.sticky_note_2_outlined),
          ),

          // ====================================================
          // TASK CHECKLISTS
          // ====================================================
          IconButton(
            tooltip: 'Task Checklists',
            onPressed: _openTaskChecklists,
            icon: const Icon(Icons.checklist_outlined),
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
                  // SEARCH FIELD
                  // ============================================
                  TextField(
                    controller: searchController,

                    autofocus: true,

                    onChanged: (value) {
                      setState(() {
                        query = value;
                      });
                    },

                    decoration: InputDecoration(
                      hintText: 'Search everything...',

                      prefixIcon: const Icon(Icons.search),

                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                searchController.clear();

                                setState(() {
                                  query = '';
                                });
                              },
                              icon: const Icon(Icons.close),
                            ),

                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 11),

                  // ============================================
                  // FILTER TYPES
                  // ============================================
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: searchTypes
                          .map(
                            (type) => Padding(
                              padding: const EdgeInsets.only(right: 7),
                              child: _typeChip(type),
                            ),
                          )
                          .toList(),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ============================================
                  // QUICK ACCESS
                  // ============================================
                  Row(
                    children: [
                      _quickAction(
                        icon: Icons.dashboard_customize_outlined,
                        title: 'Workspaces',
                        onTap: _openWorkspaceCenter,
                      ),

                      const SizedBox(width: 8),

                      _quickAction(
                        icon: Icons.sticky_note_2_outlined,
                        title: 'Notes',
                        onTap: _openTaskNotes,
                      ),

                      const SizedBox(width: 8),

                      _quickAction(
                        icon: Icons.checklist_outlined,
                        title: 'Checklists',
                        onTap: _openTaskChecklists,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ============================================
                  // EMPTY SEARCH
                  // ============================================
                  if (query.trim().isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 55),
                      child: Column(
                        children: [
                          Icon(
                            Icons.manage_search_outlined,
                            size: 70,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 12),

                          Text(
                            'Search Your Workspace',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 5),

                          Text(
                            'Search tasks, notes, checklists, templates and archive.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  // ============================================
                  // NO RESULTS
                  // ============================================
                  else if (hits.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 55),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off_outlined,
                            size: 70,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 12),

                          Text(
                            'No Results',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 5),

                          Text(
                            'Try another word or change the search filter.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 10),
                          ),
                        ],
                      ),
                    )
                  // ============================================
                  // RESULTS
                  // ============================================
                  else ...[
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Results',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${hits.length}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 9),

                    ...hits.map(_resultCard),
                  ],
                ],
              ),
            ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }
}

// ============================================================
// SEARCH KIND
// ============================================================

enum _GlobalSearchKind { task, note, template, archive, checklist }

// ============================================================
// SEARCH HIT
// ============================================================

class _GlobalSearchHit {
  final _GlobalSearchKind kind;

  final String title;
  final String subtitle;

  final TaskModel? task;

  const _GlobalSearchHit({
    required this.kind,
    required this.title,
    required this.subtitle,
    this.task,
  });
}
