import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    checkOnboarding();
  }

  Future<void> checkOnboarding() async {
    // Splash thori der show hogi
    await Future.delayed(const Duration(seconds: 2));

    final prefs = await SharedPreferences.getInstance();

    final bool onboardingCompleted =
        prefs.getBool('onboardingCompleted') ?? false;

    if (!mounted) return;

    if (onboardingCompleted) {
      // User pehle onboarding complete kar chuka hai
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      // First time user
      Navigator.pushReplacementNamed(context, '/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF315EEA),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 90, color: Colors.white),

            SizedBox(height: 20),

            Text(
              'My Tasks',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),

            SizedBox(height: 10),

            Text(
              'Plan. Organize. Achieve.',
              style: TextStyle(fontSize: 15, color: Colors.white70),
            ),

            SizedBox(height: 35),

            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
