import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../services/task_storage.dart';

class SettingsScreen extends StatefulWidget {
  final bool darkMode;
  final ValueChanged<bool> onDarkModeChanged;

  const SettingsScreen({
    super.key,
    required this.darkMode,
    required this.onDarkModeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool notificationsEnabled = true;
  bool soundEnabled = true;

  bool loading = true;
  bool changingNotifications = false;
  bool changingSound = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadSettings();
  }

  // ============================================================
  // LOAD SETTINGS
  // ============================================================

  Future<void> _loadSettings() async {
    final bool notifications =
        await NotificationService.areNotificationsEnabled();

    final bool sound = await NotificationService.isSoundEnabled();

    if (!mounted) return;

    setState(() {
      notificationsEnabled = notifications;
      soundEnabled = sound;
      loading = false;
    });
  }

  // ============================================================
  // NOTIFICATIONS ON / OFF
  // ============================================================

  Future<void> _toggleNotifications(bool value) async {
    if (changingNotifications) {
      return;
    }

    setState(() {
      changingNotifications = true;
      notificationsEnabled = value;
    });

    await NotificationService.setNotificationsEnabled(value);

    if (!mounted) return;

    setState(() {
      changingNotifications = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value ? 'Task reminders enabled' : 'Task reminders disabled',
        ),
      ),
    );
  }

  // ============================================================
  // SOUND ON / OFF
  // ============================================================

  Future<void> _toggleSound(bool value) async {
    if (changingSound) {
      return;
    }

    setState(() {
      changingSound = true;
      soundEnabled = value;
    });

    await NotificationService.setSoundEnabled(value);

    if (!mounted) return;

    setState(() {
      changingSound = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value ? 'Notification sound enabled' : 'Notification sound disabled',
        ),
      ),
    );
  }

  // ============================================================
  // TEST NOTIFICATION
  // ============================================================

  Future<void> _testNotification() async {
    if (!notificationsEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enable task reminders first')),
      );

      return;
    }

    final bool sent = await NotificationService.showTestNotification();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? soundEnabled
                    ? 'Test notification sent with sound'
                    : 'Silent test notification sent'
              : 'Notifications are disabled',
        ),
      ),
    );
  }

  // ============================================================
  // RESTORE REMINDERS
  // ============================================================

  Future<void> _restoreReminders() async {
    if (!notificationsEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enable task reminders first')),
      );

      return;
    }

    await NotificationService.restoreFuturePendingReminders();

    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Future reminders restored')));
  }

  // ============================================================
  // CLEAR ALL TASKS
  // ============================================================

  Future<void> _clearAllTasks() async {
    final bool? shouldClear = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear All Tasks?'),
          content: const Text(
            'This will permanently delete all tasks and cancel all scheduled task reminders.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Clear All',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldClear != true) {
      return;
    }

    // Cancel reminders
    await NotificationService.cancelAll();

    // Clear tasks permanently
    await TaskStorage.clearTasks();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All tasks cleared successfully')),
    );
  }

  // ============================================================
  // RESET ENTIRE APP
  // ============================================================

  Future<void> _resetEntireApp() async {
    final bool? shouldReset = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reset Entire App?'),
          content: const Text(
            'This will permanently remove all tasks, reminders, profile details and saved app settings. The app will return to its original state.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Reset App',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldReset != true) {
      return;
    }

    // ==========================================================
    // CANCEL ALL NOTIFICATIONS
    // ==========================================================

    await NotificationService.cancelAll();

    // ==========================================================
    // CLEAR TASKS
    // ==========================================================

    await TaskStorage.clearTasks();

    // ==========================================================
    // CLEAR ALL SHARED PREFERENCES
    // ==========================================================

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.clear();

    // ==========================================================
    // RESET DARK MODE
    // ==========================================================

    widget.onDarkModeChanged(false);

    if (!mounted) return;

    // ==========================================================
    // RETURN TO ONBOARDING
    // ==========================================================

    Navigator.pushNamedAndRemoveUntil(context, '/onboarding', (route) => false);
  }

  // ============================================================
  // SHOW ONBOARDING AGAIN
  // ============================================================

  Future<void> _showOnboardingAgain() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setBool('onboardingCompleted', false);

    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(context, '/onboarding', (route) => false);
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(title: const Text('Settings')),

      // ========================================================
      // BODY
      // ========================================================
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // ==============================================
                // APPEARANCE
                // ==============================================
                const Text(
                  'Appearance',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Card(
                  child: SwitchListTile(
                    value: widget.darkMode,
                    onChanged: widget.onDarkModeChanged,
                    secondary: const Icon(Icons.dark_mode_outlined),
                    title: const Text('Dark Mode'),
                    subtitle: const Text('Use dark theme'),
                  ),
                ),

                const SizedBox(height: 25),

                // ==============================================
                // NOTIFICATIONS
                // ==============================================
                const Text(
                  'Notifications',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Card(
                  child: Column(
                    children: [
                      // ========================================
                      // TASK REMINDERS
                      // ========================================
                      SwitchListTile(
                        value: notificationsEnabled,
                        onChanged: changingNotifications
                            ? null
                            : _toggleNotifications,
                        secondary: Icon(
                          notificationsEnabled
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                        ),
                        title: const Text('Task Reminders'),
                        subtitle: Text(
                          changingNotifications
                              ? 'Updating reminders...'
                              : notificationsEnabled
                              ? 'Notifications are enabled'
                              : 'Notifications are disabled',
                        ),
                      ),

                      const Divider(height: 1),

                      // ========================================
                      // SOUND
                      // ========================================
                      SwitchListTile(
                        value: soundEnabled,
                        onChanged: notificationsEnabled && !changingSound
                            ? _toggleSound
                            : null,
                        secondary: Icon(
                          soundEnabled
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                        ),
                        title: const Text('Sound'),
                        subtitle: Text(
                          changingSound
                              ? 'Updating reminders...'
                              : soundEnabled
                              ? 'Notification sound is on'
                              : 'Notifications will be silent',
                        ),
                      ),

                      const Divider(height: 1),

                      // ========================================
                      // TEST
                      // ========================================
                      ListTile(
                        enabled: notificationsEnabled,
                        leading: Icon(
                          soundEnabled
                              ? Icons.notifications_none
                              : Icons.notifications_off_outlined,
                        ),
                        title: const Text('Test Notification'),
                        subtitle: Text(
                          soundEnabled
                              ? 'Send notification with sound'
                              : 'Send silent notification',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: notificationsEnabled ? _testNotification : null,
                      ),

                      const Divider(height: 1),

                      // ========================================
                      // RESTORE
                      // ========================================
                      ListTile(
                        enabled: notificationsEnabled,
                        leading: const Icon(Icons.restore_outlined),
                        title: const Text('Restore Reminders'),
                        subtitle: const Text('Reschedule future pending tasks'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: notificationsEnabled ? _restoreReminders : null,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                // ==============================================
                // DATA MANAGEMENT
                // ==============================================
                const Text(
                  'Data Management',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Card(
                  child: Column(
                    children: [
                      // ========================================
                      // CLEAR TASKS
                      // ========================================
                      ListTile(
                        leading: const Icon(
                          Icons.delete_sweep_outlined,
                          color: Colors.red,
                        ),
                        title: const Text(
                          'Clear All Tasks',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Delete all tasks and task reminders',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _clearAllTasks,
                      ),

                      const Divider(height: 1),

                      // ========================================
                      // RESET APP
                      // ========================================
                      ListTile(
                        leading: const Icon(
                          Icons.restart_alt_outlined,
                          color: Colors.red,
                        ),
                        title: const Text(
                          'Reset Entire App',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Delete all data and restore default settings',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _resetEntireApp,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                // ==============================================
                // PREFERENCES
                // ==============================================
                const Text(
                  'Preferences',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.slideshow_outlined),
                        title: const Text('Show Onboarding Again'),
                        subtitle: const Text('View introduction screens again'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showOnboardingAgain,
                      ),

                      const Divider(height: 1),

                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('About App'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          showAboutDialog(
                            context: context,
                            applicationName: 'Task Manager',
                            applicationVersion: '1.0.0',
                            applicationIcon: const Icon(
                              Icons.check_circle_outline,
                              size: 40,
                            ),
                            children: const [
                              Text('A simple task manager application.'),
                            ],
                          );
                        },
                      ),

                      const Divider(height: 1),

                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Licenses'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          showLicensePage(
                            context: context,
                            applicationName: 'Task Manager',
                            applicationVersion: '1.0.0',
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                // ==============================================
                // NOTIFICATION STATUS
                // ==============================================
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8EDFF),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        notificationsEnabled
                            ? soundEnabled
                                  ? Icons.notifications_active_outlined
                                  : Icons.notifications_none
                            : Icons.notifications_off_outlined,
                        color: const Color(0xFF2456DF),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Text(
                          !notificationsEnabled
                              ? 'Task reminders are currently disabled.'
                              : soundEnabled
                              ? 'Task reminders are enabled with sound.'
                              : 'Task reminders are enabled in silent mode.',
                          style: const TextStyle(height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),
              ],
            ),
    );
  }
}
