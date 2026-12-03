import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/task_storage.dart';
import 'services/notification_service.dart';

import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/add_task_screen.dart';
import 'screens/task_details_screen.dart';
import 'screens/empty_task_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/history_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/calendar_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load tasks first because notification service
  // uses taskList when restoring reminders.
  await TaskStorage.loadTasks();

  await NotificationService.initialize();

  final SharedPreferences prefs = await SharedPreferences.getInstance();

  final bool savedDarkMode = prefs.getBool('darkMode') ?? false;

  runApp(MyTasksApp(initialDarkMode: savedDarkMode));
}

class MyTasksApp extends StatefulWidget {
  final bool initialDarkMode;

  const MyTasksApp({super.key, required this.initialDarkMode});

  @override
  State<MyTasksApp> createState() => _MyTasksAppState();
}

class _MyTasksAppState extends State<MyTasksApp> {
  late bool darkMode;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    darkMode = widget.initialDarkMode;
  }

  // ============================================================
  // DARK MODE
  // ============================================================

  Future<void> _changeDarkMode(bool value) async {
    setState(() {
      darkMode = value;
    });

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setBool('darkMode', value);
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Task Manager',

      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,

      // ========================================================
      // LIGHT THEME
      // ========================================================
      theme: ThemeData(
        useMaterial3: true,

        brightness: Brightness.light,

        colorSchemeSeed: const Color(0xFF2456DF),

        scaffoldBackgroundColor: const Color(0xFFF7F8FC),

        appBarTheme: const AppBarTheme(centerTitle: false),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,

          fillColor: Colors.white,

          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2456DF), width: 1.5),
          ),
        ),

        cardTheme: CardThemeData(
          elevation: 1,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),

        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF2456DF),
          foregroundColor: Colors.white,
        ),
      ),

      // ========================================================
      // DARK THEME
      // ========================================================
      darkTheme: ThemeData(
        useMaterial3: true,

        brightness: Brightness.dark,

        colorSchemeSeed: const Color(0xFF2456DF),

        scaffoldBackgroundColor: const Color(0xFF111318),

        appBarTheme: const AppBarTheme(
          centerTitle: false,
          backgroundColor: Color(0xFF111318),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,

          fillColor: const Color(0xFF1D2027),

          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade700),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF6F8FFF), width: 1.5),
          ),
        ),

        cardTheme: CardThemeData(
          elevation: 1,
          color: const Color(0xFF1D2027),
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),

        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF6F8FFF),
          foregroundColor: Colors.white,
        ),
      ),

      // ========================================================
      // ROUTES
      // ========================================================
      initialRoute: '/',

      routes: {
        '/': (context) => const SplashScreen(),

        '/onboarding': (context) => const OnboardingScreen(),

        '/home': (context) => const HomeScreen(),

        '/tasks': (context) => const TasksScreen(),

        '/add-task': (context) => const AddTaskScreen(),

        '/task-details': (context) => const TaskDetailsScreen(),

        '/empty': (context) => const EmptyTaskScreen(),

        '/profile': (context) => const ProfileScreen(),

        '/history': (context) => const HistoryScreen(),

        '/statistics': (context) => const StatisticsScreen(),

        '/calendar': (context) => const CalendarScreen(),

        '/settings': (context) => SettingsScreen(
          darkMode: darkMode,
          onDarkModeChanged: _changeDarkMode,
        ),
      },
    );
  }
}
