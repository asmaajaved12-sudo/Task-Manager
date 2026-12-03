import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();

  int currentPage = 0;

  final List<OnboardingData> pages = [
    OnboardingData(
      title: 'Plan Your Day',
      description: 'Create tasks, set priorities and plan your day with ease.',
      icon: Icons.calendar_today_outlined,
      centerTitle: 'Plan Everything',
      centerSubtitle: 'Create and organize your daily tasks',
    ),
    OnboardingData(
      title: 'Stay Organized',
      description:
          'Group tasks, manage deadlines and keep everything important in one simple workspace.',
      icon: Icons.checklist_rounded,
      centerTitle: 'Everything',
      centerSubtitle: 'Organize your tasks',
    ),
    OnboardingData(
      title: 'Accomplish More',
      description:
          'Track your progress, complete your tasks and achieve your goals.',
      icon: Icons.emoji_events_outlined,
      centerTitle: 'Reach Your Goals',
      centerSubtitle: 'Complete tasks and track progress',
    ),
  ];

  // ============================================================
  // NEXT BUTTON
  // ============================================================

  Future<void> nextPage() async {
    if (currentPage < pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool('onboardingCompleted', true);

      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  // ============================================================
  // SKIP BUTTON
  // ============================================================

  Future<void> skipOnboarding() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('onboardingCompleted', true);

    if (!mounted) return;

    Navigator.pushReplacementNamed(context, '/home');
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8FF),

      body: SafeArea(
        child: Column(
          children: [
            // =================================================
            // TOP BAR
            // =================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EDFF),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.explore_outlined,
                          size: 17,
                          color: Color(0xFF2F5BEA),
                        ),

                        const SizedBox(width: 7),

                        Text(
                          'Step ${currentPage + 1} of ${pages.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  TextButton(
                    onPressed: skipOnboarding,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: Colors.grey, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),

            // =================================================
            // PAGE VIEW
            // =================================================
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: pages.length,
                onPageChanged: (index) {
                  setState(() {
                    currentPage = index;
                  });
                },
                itemBuilder: (context, index) {
                  return _onboardingPage(pages[index], index);
                },
              ),
            ),

            // =================================================
            // PAGE INDICATORS
            // =================================================
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(pages.length, (index) {
                final bool selected = index == currentPage;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: selected ? 32 : 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF315EEA)
                        : const Color(0xFFD0D4E0),
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              }),
            ),

            const SizedBox(height: 22),

            // =================================================
            // NEXT / GET STARTED
            // =================================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: nextPage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF315EEA),
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        currentPage == pages.length - 1
                            ? 'Get Started'
                            : 'Next',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(width: 10),

                      const Icon(Icons.arrow_forward, size: 20),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }

  // ===========================================================
  // EACH ONBOARDING PAGE
  // ===========================================================

  Widget _onboardingPage(OnboardingData data, int index) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              children: [
                const SizedBox(height: 10),

                // ==============================================
                // LARGE CARD
                // ==============================================
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 225),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE8EBFF), Color(0xFFD8F9F0)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Container(
                      width: 185,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 22,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE8EDFF),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              data.icon,
                              color: const Color(0xFF315EEA),
                              size: 30,
                            ),
                          ),

                          const SizedBox(height: 14),

                          Text(
                            data.centerTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            data.centerSubtitle,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // ==============================================
                // STEP CARDS
                // ==============================================
                Row(
                  children: [
                    Expanded(child: _smallStep('Plan Day', 0)),

                    const SizedBox(width: 8),

                    Expanded(child: _smallStep('Organize', 1)),

                    const SizedBox(width: 8),

                    Expanded(child: _smallStep('Accomplish', 2)),
                  ],
                ),

                const SizedBox(height: 24),

                // ==============================================
                // TITLE
                // ==============================================
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF181A25),
                  ),
                ),

                const SizedBox(height: 12),

                // ==============================================
                // DESCRIPTION
                // ==============================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    data.description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: Color(0xFF555867),
                    ),
                  ),
                ),

                const SizedBox(height: 25),
              ],
            ),
          ),
        );
      },
    );
  }

  // ===========================================================
  // SMALL STEP
  // ===========================================================

  Widget _smallStep(String title, int index) {
    final bool active = currentPage == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: active ? Colors.white : const Color(0xFFF0F2FA),
        borderRadius: BorderRadius.circular(14),
        boxShadow: active
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: active ? const Color(0xFF315EEA) : const Color(0xFFA7ADBC),
              shape: BoxShape.circle,
            ),
          ),

          const SizedBox(width: 6),

          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                color: active ? const Color(0xFF181A25) : Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ONBOARDING DATA MODEL

class OnboardingData {
  final String title;
  final String description;
  final IconData icon;
  final String centerTitle;
  final String centerSubtitle;

  OnboardingData({
    required this.title,
    required this.description,
    required this.icon,
    required this.centerTitle,
    required this.centerSubtitle,
  });
}
