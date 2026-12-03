import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/task_storage.dart';

class CategoryManagerScreen extends StatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  State<CategoryManagerScreen> createState() => _CategoryManagerScreenState();
}

class _CategoryManagerScreenState extends State<CategoryManagerScreen> {
  List<String> customCategories = [];

  bool loading = true;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadCategories();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _loadCategories() async {
    final List<String> custom = await CategoryStorage.getCustomCategories();

    if (!mounted) {
      return;
    }

    setState(() {
      customCategories = custom;

      loading = false;
    });
  }

  // ============================================================
  // NAME DIALOG
  // ============================================================

  Future<String?> _showNameDialog({
    required String title,
    String initialValue = '',
    required String actionText,
  }) async {
    final TextEditingController controller = TextEditingController(
      text: initialValue,
    );

    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 25,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Category name'),
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value.trim());
            },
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
                Navigator.pop(dialogContext, controller.text.trim());
              },
              child: Text(actionText),
            ),
          ],
        );
      },
    );

    controller.dispose();

    return result;
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // ADD
  // ============================================================

  Future<void> _addCategory() async {
    final String? value = await _showNameDialog(
      title: 'New Category',
      actionText: 'Add',
    );

    if (value == null) {
      return;
    }

    final String? error = await CategoryStorage.addCustomCategory(value);

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);

      return;
    }

    await _loadCategories();

    if (!mounted) {
      return;
    }

    _showMessage('"$value" category added.');
  }

  // ============================================================
  // RENAME
  // ============================================================

  Future<void> _renameCategory(String oldName) async {
    final String? newName = await _showNameDialog(
      title: 'Rename Category',
      initialValue: oldName,
      actionText: 'Rename',
    );

    if (newName == null) {
      return;
    }

    final String? error = await CategoryStorage.renameCustomCategory(
      oldName: oldName,
      newName: newName,
    );

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);

      return;
    }

    // Existing tasks also receive the new category name.
    for (final TaskModel task in taskList) {
      if (task.category.toLowerCase() == oldName.toLowerCase()) {
        task.category = newName;
      }
    }

    await TaskStorage.saveTasks();

    await _loadCategories();

    if (!mounted) {
      return;
    }

    _showMessage('"$oldName" renamed to "$newName".');
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteCategory(String category) async {
    final int taskCount = taskList
        .where((task) => task.category.toLowerCase() == category.toLowerCase())
        .length;

    if (taskCount > 0) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(Icons.info_outline),
            title: const Text('Category In Use'),
            content: Text(
              '$taskCount ${taskCount == 1 ? 'task is' : 'tasks are'} currently using "$category". Move those tasks to another category before deleting it.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('OK'),
              ),
            ],
          );
        },
      );

      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Category?'),
          content: Text('Delete "$category"?'),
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

    if (confirm != true) {
      return;
    }

    final String? error = await CategoryStorage.deleteCustomCategory(category);

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);

      return;
    }

    await _loadCategories();

    if (!mounted) {
      return;
    }

    _showMessage('"$category" deleted.');
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Categories')),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
              children: [
                // ==========================================
                // DEFAULT
                // ==========================================
                const Text(
                  'Default Categories',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Default categories always stay available.',
                  style: TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 12),

                ...CategoryStorage.defaultCategories.map((category) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.folder_outlined),
                      ),
                      title: Text(category),
                      trailing: const Chip(label: Text('Default')),
                    ),
                  );
                }),

                const SizedBox(height: 24),

                // ==========================================
                // CUSTOM
                // ==========================================
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Custom Categories',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    Text(
                      '${customCategories.length}',
                      style: const TextStyle(
                        color: Color(0xFF2456DF),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                if (customCategories.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.create_new_folder_outlined,
                          size: 50,
                          color: Color(0xFF2456DF),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'No custom categories',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Create categories for projects, clients, fitness, shopping and more.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),

                ...customCategories.map((category) {
                  final int count = taskList
                      .where(
                        (task) =>
                            task.category.toLowerCase() ==
                            category.toLowerCase(),
                      )
                      .length;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.label_outline),
                      ),
                      title: Text(category),
                      subtitle: Text('$count ${count == 1 ? 'task' : 'tasks'}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Rename',
                            onPressed: () {
                              _renameCategory(category);
                            },
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () {
                              _deleteCategory(category);
                            },
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCategory,
        icon: const Icon(Icons.add),
        label: const Text('New Category'),
      ),
    );
  }
}
