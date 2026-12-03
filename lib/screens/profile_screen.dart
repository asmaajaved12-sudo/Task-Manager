import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String defaultName = 'Task Manager User';

  static const String defaultEmail = 'user@example.com';

  static const String defaultBio = 'Stay organized and get things done.';

  String userName = defaultName;
  String userEmail = defaultEmail;
  String userBio = defaultBio;

  bool loading = true;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  // ============================================================
  // LOAD PROFILE
  // ============================================================

  Future<void> _loadProfile() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      userName = prefs.getString('userName') ?? defaultName;

      userEmail = prefs.getString('userEmail') ?? defaultEmail;

      userBio = prefs.getString('userBio') ?? defaultBio;

      loading = false;
    });
  }

  // ============================================================
  // EMAIL VALIDATION
  // ============================================================

  bool _isValidEmail(String email) {
    final RegExp emailRegex = RegExp(
      r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
    );

    return emailRegex.hasMatch(email.trim());
  }

  // ============================================================
  // SAVE PROFILE
  // ============================================================

  Future<void> _saveProfile({
    required String name,
    required String email,
    required String bio,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString('userName', name);

    await prefs.setString('userEmail', email);

    await prefs.setString('userBio', bio);

    if (!mounted) return;

    setState(() {
      userName = name;
      userEmail = email;
      userBio = bio;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully')),
    );
  }

  // ============================================================
  // EDIT PROFILE
  // ============================================================

  Future<void> _editProfile() async {
    final TextEditingController nameController = TextEditingController(
      text: userName,
    );

    final TextEditingController emailController = TextEditingController(
      text: userEmail,
    );

    final TextEditingController bioController = TextEditingController(
      text: userBio,
    );

    final bool? shouldSave = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ==============================================
                // NAME
                // ==============================================
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),

                const SizedBox(height: 15),

                // ==============================================
                // EMAIL
                // ==============================================
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'example@email.com',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),

                const SizedBox(height: 15),

                // ==============================================
                // BIO
                // ==============================================
                TextField(
                  controller: bioController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Bio',
                    prefixIcon: Icon(Icons.info_outline),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            // ================================================
            // CANCEL
            // ================================================
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            // ================================================
            // SAVE
            // ================================================
            ElevatedButton(
              onPressed: () {
                final String name = nameController.text.trim();

                final String email = emailController.text.trim();

                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter your name')),
                  );

                  return;
                }

                if (email.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter your email')),
                  );

                  return;
                }

                if (!_isValidEmail(email)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a valid email address'),
                    ),
                  );

                  return;
                }

                Navigator.pop(dialogContext, true);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (shouldSave == true) {
      await _saveProfile(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        bio: bioController.text.trim(),
      );
    }

    nameController.dispose();
    emailController.dispose();
    bioController.dispose();
  }

  // ============================================================
  // RESET PROFILE
  // ============================================================

  Future<void> _resetProfile() async {
    final bool? shouldReset = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reset Profile?'),
          content: const Text(
            'Your saved name, email and bio will be reset to default values.',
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
                'Reset',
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

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove('userName');

    await prefs.remove('userEmail');

    await prefs.remove('userBio');

    if (!mounted) return;

    setState(() {
      userName = defaultName;
      userEmail = defaultEmail;
      userBio = defaultBio;
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile reset successfully')));
  }

  // ============================================================
  // INITIALS
  // ============================================================

  String _getInitials() {
    final String name = userName.trim();

    if (name.isEmpty) {
      return 'U';
    }

    final List<String> parts = name
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'U';
    }

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    final String first = parts.first.substring(0, 1);

    final String last = parts.last.substring(0, 1);

    return '$first$last'.toUpperCase();
  }

  // ============================================================
  // STAT CARD
  // ============================================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, size: 28, color: const Color(0xFF2456DF)),

              const SizedBox(height: 8),

              Text(
                value,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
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
    final int totalTasks = taskList.length;

    final int completedTasks = taskList.where((task) => task.completed).length;

    final int pendingTasks = taskList.where((task) => !task.completed).length;

    return Scaffold(
      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.pushNamed(context, '/settings');
            },
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
          ),
        ],
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  // ============================================
                  // AVATAR
                  // ============================================
                  Center(
                    child: CircleAvatar(
                      radius: 55,
                      backgroundColor: const Color(0xFFE8EDFF),
                      child: Text(
                        _getInitials(),
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2456DF),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ============================================
                  // NAME
                  // ============================================
                  Text(
                    userName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  // ============================================
                  // EMAIL
                  // ============================================
                  Text(
                    userEmail,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 15),
                  ),

                  const SizedBox(height: 12),

                  // ============================================
                  // BIO
                  // ============================================
                  Text(
                    userBio.isEmpty ? 'No bio added.' : userBio,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  ),

                  const SizedBox(height: 22),

                  // ============================================
                  // EDIT
                  // ============================================
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _editProfile,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // ============================================
                  // STATS
                  // ============================================
                  const Text(
                    'Task Statistics',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      _statCard(
                        title: 'Total',
                        value: totalTasks.toString(),
                        icon: Icons.assignment_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Completed',
                        value: completedTasks.toString(),
                        icon: Icons.check_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Pending',
                        value: pendingTasks.toString(),
                        icon: Icons.pending_actions,
                      ),
                    ],
                  ),

                  const SizedBox(height: 25),

                  // ============================================
                  // OPTIONS
                  // ============================================
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.checklist_outlined),
                          title: const Text('My Tasks'),
                          subtitle: const Text('View all your tasks'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.pushReplacementNamed(context, '/tasks');
                          },
                        ),

                        const Divider(height: 1),

                        ListTile(
                          leading: const Icon(Icons.settings_outlined),
                          title: const Text('Settings'),
                          subtitle: const Text('Notifications and appearance'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.pushNamed(context, '/settings');
                          },
                        ),

                        const Divider(height: 1),

                        // ======================================
                        // RESET PROFILE
                        // ======================================
                        ListTile(
                          leading: const Icon(
                            Icons.restart_alt,
                            color: Colors.red,
                          ),
                          title: const Text(
                            'Reset Profile',
                            style: TextStyle(color: Colors.red),
                          ),
                          subtitle: const Text(
                            'Restore default profile details',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _resetProfile,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 90),
                ],
              ),
            ),

      // ========================================================
      // BOTTOM NAV
      // ========================================================
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 2,
        onTap: (index) {
          if (index == 0) {
            Navigator.pushReplacementNamed(context, '/home');
          }

          if (index == 1) {
            Navigator.pushReplacementNamed(context, '/tasks');
          }

          if (index == 2) {
            return;
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.check_box_outlined),
            activeIcon: Icon(Icons.check_box),
            label: 'Tasks',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
