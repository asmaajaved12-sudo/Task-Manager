import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  final bool darkMode;
  final ValueChanged<bool>? onDarkModeChanged;

  const SettingsScreen({
    super.key,
    this.darkMode = false,
    this.onDarkModeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color primary = Color(0xFF1D4ED8);
  static const Color success = Color(0xFF10B981);
  static const Color background = Color(0xFFFBFAFC);
  static const Color onSurface = Color(0xFF111827);
  static const Color error = Color(0xFFEF4444);

  static const Color border = Color(0xFFE8EAF2);
  static const Color muted = Color(0xFF667085);

  bool taskChecked = false;
  bool customChecked = true;
  bool selectedChip = true;
  bool loading = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),

            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle(
                      icon: Icons.palette_outlined,
                      title: '1. Color Tokens',
                      rightText: 'ThemeData.light()',
                    ),

                    const SizedBox(height: 10),

                    _colorTokens(),

                    const SizedBox(height: 20),

                    _sectionTitle(
                      icon: Icons.check_box_outlined,
                      title: '2. TaskCardComponent',
                      rightText: 'StatelessWidget',
                    ),

                    const SizedBox(height: 12),

                    _stateLabel(
                      left: 'STATE A: PENDING',
                      right: 'isChecked: false',
                      color: primary,
                    ),

                    const SizedBox(height: 8),

                    _pendingTaskCard(),

                    const SizedBox(height: 12),

                    _stateLabel(
                      left: 'STATE B: COMPLETED',
                      right: 'isChecked: true',
                      color: const Color(0xFF047857),
                    ),

                    const SizedBox(height: 8),

                    _completedTaskCard(),

                    const SizedBox(height: 22),

                    _sectionTitle(
                      icon: Icons.touch_app_outlined,
                      title: '3. Button States Matrix',
                      rightText: 'AppPrimaryButton',
                    ),

                    const SizedBox(height: 10),

                    _buttonMatrix(),

                    const SizedBox(height: 22),

                    _sectionTitle(
                      icon: Icons.tune,
                      title: '4. Form Inputs & Toggles',
                      rightText: 'TextFormField',
                    ),

                    const SizedBox(height: 10),

                    _formSection(),

                    const SizedBox(height: 22),

                    _sectionTitle(
                      icon: Icons.filter_alt_outlined,
                      title: '5. Filter Chips & Badges',
                      rightText: 'Wrap / Chip',
                    ),

                    const SizedBox(height: 10),

                    _chipsSection(),

                    const SizedBox(height: 22),

                    _sectionTitle(
                      icon: Icons.hourglass_empty,
                      title: '6. Skeletons & Feedback',
                      rightText: 'Shimmer & Banner',
                    ),

                    const SizedBox(height: 10),

                    _skeletonCard(),

                    const SizedBox(height: 14),

                    _networkErrorCard(),

                    const SizedBox(height: 14),

                    _exportCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _header(BuildContext context) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9FF),
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: .04)),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(25),
            onTap: () {
              Navigator.pop(context);
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back, size: 26, color: onSurface),
            ),
          ),

          const SizedBox(width: 17),

          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF3976ED),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.notes_rounded,
                  size: 24,
                  color: Color(0xFF8CB2FF),
                ),
                Positioned(
                  bottom: 5,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: success,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          const Text(
            'Settings',
            style: TextStyle(
              color: onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w500,
            ),
          ),

          const Spacer(),

          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.more_vert, size: 25, color: onSurface),
          ),

          const SizedBox(width: 9),

          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFFE6E8EE),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person, color: Color(0xFF444A57)),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // COMMON SECTION TITLE
  // ============================================================

  Widget _sectionTitle({
    required IconData icon,
    required String title,
    required String rightText,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF003BBE)),

        const SizedBox(width: 5),

        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        Text(
          rightText,
          style: const TextStyle(color: Color(0xFF4E5360), fontSize: 10),
        ),
      ],
    );
  }

  // ============================================================
  // 1. COLOR TOKENS
  // ============================================================

  Widget _colorTokens() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _colorTokenCard(
                title: 'Primary',
                hex: '0xFF1D4ED8',
                description: 'Brand Core',
                descriptionHex: '#2563EB',
                color: primary,
                foreground: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _colorTokenCard(
                title: 'Success',
                hex: '0xFF10B981',
                description: 'Task Complete',
                descriptionHex: '#10B981',
                color: success,
                foreground: Colors.white,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        Row(
          children: [
            Expanded(
              child: _colorTokenCard(
                title: 'Background',
                hex: '0xFFFBFAFC',
                description: 'Scaffold Canvas',
                descriptionHex: '#FBFAFC',
                color: const Color(0xFFE8EEFF),
                foreground: onSurface,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _colorTokenCard(
                title: 'Surface',
                hex: '0xFFFFFFFF',
                description: 'Card & Sheets',
                descriptionHex: '#FFFFFF',
                color: Colors.white,
                foreground: onSurface,
                outlined: true,
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        Row(
          children: [
            Expanded(
              child: _colorTokenCard(
                title: 'On-Surface',
                hex: '0xFF111827',
                description: 'Primary Text',
                descriptionHex: '#111827',
                color: onSurface,
                foreground: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _colorTokenCard(
                title: 'Error',
                hex: '0xFFEF4444',
                description: 'Validation State',
                descriptionHex: '#EF4444',
                color: const Color(0xFFD51F26),
                foreground: Colors.white,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _colorTokenCard({
    required String title,
    required String hex,
    required String description,
    required String descriptionHex,
    required Color color,
    required Color foreground,
    bool outlined = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            height: 41,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(7),
              border: outlined ? Border.all(color: border) : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(hex, style: TextStyle(color: foreground, fontSize: 8)),
              ],
            ),
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              Expanded(
                child: Text(
                  description,
                  style: const TextStyle(color: Color(0xFF5F6471), fontSize: 9),
                ),
              ),
              Text(
                descriptionHex,
                style: const TextStyle(color: onSurface, fontSize: 8),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // 2. TASK CARD
  // ============================================================

  Widget _stateLabel({
    required String left,
    required String right,
    required Color color,
  }) {
    return Row(
      children: [
        Text(
          left,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(right, style: const TextStyle(color: onSurface, fontSize: 9)),
      ],
    );
  }

  Widget _pendingTaskCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              setState(() {
                taskChecked = !taskChecked;
              });
            },
            child: Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                color: taskChecked ? success : const Color(0xFFEAF0FC),
                borderRadius: BorderRadius.circular(6),
              ),
              child: taskChecked
                  ? const Icon(Icons.check, size: 15, color: Colors.white)
                  : null,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prepare Q3 quarterly investor ...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 5),

                Row(
                  children: [
                    _smallBadge(
                      'Strategy',
                      const Color(0xFFE8ECFA),
                      const Color(0xFF34405B),
                    ),
                    const SizedBox(width: 5),
                    const Text('•', style: TextStyle(color: muted)),
                    const SizedBox(width: 4),
                    const Icon(Icons.schedule, size: 11, color: muted),
                    const SizedBox(width: 3),
                    const Text(
                      '04:30 PM',
                      style: TextStyle(color: muted, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(
            width: 33,
            height: 33,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F4FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.more_vert,
              size: 18,
              color: Color(0xFF43506A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _completedTaskCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4FD),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 21,
            height: 21,
            decoration: BoxDecoration(
              color: const Color(0xFF047857),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.check, size: 15, color: Colors.white),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sync with engineering on releas...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF5C6270),
                    decoration: TextDecoration.lineThrough,
                  ),
                ),

                const SizedBox(height: 5),

                Row(
                  children: [
                    _smallBadge(
                      'DevOps',
                      const Color(0xFFE7EAF4),
                      const Color(0xFF596170),
                    ),
                    const SizedBox(width: 5),
                    const Text('•', style: TextStyle(color: muted)),
                    const SizedBox(width: 4),
                    const Icon(Icons.schedule, size: 11, color: muted),
                    const SizedBox(width: 3),
                    const Text(
                      '11:15 AM',
                      style: TextStyle(color: muted, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Icon(Icons.done_all, color: Color(0xFFB7BBD0), size: 17),
        ],
      ),
    );
  }

  // ============================================================
  // 3. BUTTON STATES MATRIX
  // ============================================================

  Widget _buttonMatrix() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [
              _buttonExample(
                title: 'Default (Idle)',
                child: ElevatedButton(
                  onPressed: () {},
                  style: _blueButtonStyle(),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Save Priority'),
                      SizedBox(width: 5),
                      Icon(Icons.arrow_forward, size: 15),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),

              _buttonExample(
                title: 'Disabled (Null OnTap)',
                child: ElevatedButton(
                  onPressed: null,
                  style: ElevatedButton.styleFrom(
                    disabledBackgroundColor: const Color(0xFFDDE3F1),
                    disabledForegroundColor: const Color(0xFF7D8492),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  child: const Text('Save Priority ⊘'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: Column(
            children: [
              _buttonExample(
                title: 'Pressed / Active',
                child: ElevatedButton(
                  onPressed: () {},
                  style: _blueButtonStyle(),
                  child: const Text('Save Priority ✓'),
                ),
              ),

              const SizedBox(height: 8),

              _buttonExample(
                title: 'Loading State',
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      loading = !loading;
                    });
                  },
                  style: _blueButtonStyle(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (loading) ...[
                        const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF7DA4FF),
                          ),
                        ),
                        const SizedBox(width: 7),
                      ],
                      const Text('Syncing...'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buttonExample({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 8, color: Color(0xFF4E5360)),
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, height: 40, child: child),
        ],
      ),
    );
  }

  ButtonStyle _blueButtonStyle() {
    return ElevatedButton.styleFrom(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 1,
      textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
    );
  }

  // ============================================================
  // 4. FORM INPUTS
  // ============================================================

  Widget _formSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Input: Default',
            style: TextStyle(fontSize: 9, color: Color(0xFF3E4655)),
          ),

          const SizedBox(height: 7),

          _inputBox(
            hint: 'Enter project title...',
            suffix: Icons.edit_outlined,
          ),

          const SizedBox(height: 12),

          const Text(
            'Input: Focused State',
            style: TextStyle(fontSize: 9, color: primary),
          ),

          const SizedBox(height: 7),

          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(7),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .10),
                  blurRadius: 7,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Q3 Product Roadmapping',
                    style: TextStyle(color: onSurface, fontSize: 11),
                  ),
                ),
                CircleAvatar(radius: 3, backgroundColor: primary),
              ],
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Input: Validation Error',
            style: TextStyle(fontSize: 9, color: error),
          ),

          const SizedBox(height: 7),

          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEEEE),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Meeting notes cannot be empty',
                    style: TextStyle(color: Color(0xFFD3131B), fontSize: 11),
                  ),
                ),
                Icon(Icons.error_outline, size: 17, color: error),
              ],
            ),
          ),

          const SizedBox(height: 5),

          const Row(
            children: [
              Icon(Icons.error_outline, size: 11, color: error),
              SizedBox(width: 4),
              Text(
                'String length must be > 5 characters',
                style: TextStyle(color: error, fontSize: 8),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Text(
            'Checkbox States (CustomCheckboxWidget)',
            style: TextStyle(color: onSurface, fontSize: 8),
          ),

          const SizedBox(height: 7),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F5FD),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      customChecked = false;
                    });
                  },
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3E8F4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),

                const SizedBox(width: 7),

                const Text(
                  'Unchecked',
                  style: TextStyle(fontSize: 10, color: Color(0xFF4D5360)),
                ),

                const Spacer(),

                GestureDetector(
                  onTap: () {
                    setState(() {
                      customChecked = !customChecked;
                    });
                  },
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFF047857),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),

                const SizedBox(width: 7),

                const Text(
                  'Checked (Emerald)',
                  style: TextStyle(fontSize: 10, color: Color(0xFF4D5360)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputBox({required String hint, IconData? suffix}) {
    return Container(
      height: 43,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3FD),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              hint,
              style: const TextStyle(color: Color(0xFF8A909E), fontSize: 10),
            ),
          ),
          if (suffix != null)
            Icon(suffix, size: 15, color: const Color(0xFFBBC1D1)),
        ],
      ),
    );
  }

  // ============================================================
  // 5. FILTER CHIPS
  // ============================================================

  Widget _chipsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Wrap(
        spacing: 7,
        runSpacing: 8,
        children: [
          GestureDetector(
            onTap: () {
              setState(() {
                selectedChip = true;
              });
            },
            child: _chip(
              '✓  Selected Chip',
              selectedChip ? const Color(0xFF003BBB) : const Color(0xFFF0F2FA),
              selectedChip ? Colors.white : onSurface,
            ),
          ),

          GestureDetector(
            onTap: () {
              setState(() {
                selectedChip = false;
              });
            },
            child: _chip(
              'Unselected Chip',
              const Color(0xFFF0F2FA),
              const Color(0xFF4E5360),
            ),
          ),

          _chip(
            '#  With Icon',
            const Color(0xFFF0F2FA),
            const Color(0xFF394050),
          ),

          _chip(
            'High Priority',
            const Color(0xFFE7ECFF),
            const Color(0xFF1C3C97),
            small: true,
          ),

          _chip(
            'Done',
            const Color(0xFF62E8AB),
            const Color(0xFF00633F),
            small: true,
          ),

          _chip(
            'In Review',
            const Color(0xFFFFE4B8),
            const Color(0xFF764300),
            small: true,
          ),

          _chip(
            'Blocked',
            const Color(0xFFFFD9D9),
            const Color(0xFFA31318),
            small: true,
          ),
        ],
      ),
    );
  }

  Widget _chip(
    String text,
    Color background,
    Color foreground, {
    bool small = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 9 : 13,
        vertical: small ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: small ? 8 : 9,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ============================================================
  // 6. SKELETON & FEEDBACK
  // ============================================================

  Widget _skeletonCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'TaskCardSkeleton (Animated Shimmer)',
                  style: TextStyle(color: Color(0xFF4C5260), fontSize: 8),
                ),
              ),
              Text(
                'Duration: 1200ms',
                style: TextStyle(color: muted, fontSize: 8),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Container(
            height: 51,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F3FD),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Container(
                  width: 19,
                  height: 19,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE4F3),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 9,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDE4F3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Container(
                            width: 45,
                            height: 7,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDDE4F3),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Container(
                            width: 63,
                            height: 7,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDDE4F3),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const CircleAvatar(
                  radius: 12,
                  backgroundColor: Color(0xFFDDE4F3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _networkErrorCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE8E9),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: BoxDecoration(
                  color: const Color(0xFFBF151B),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.sync_problem,
                  color: Colors.white,
                  size: 18,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Network Sync Failed',
                      style: TextStyle(
                        color: Color(0xFFB20F16),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Could not pull cloud changes. Your local database remains intact.',
                      style: TextStyle(
                        color: Color(0xFFC13A3F),
                        fontSize: 8,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const Text(
                'HTTP 503',
                style: TextStyle(color: Color(0xFFB3161C), fontSize: 8),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const SizedBox(width: 41),

              ElevatedButton.icon(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC5161D),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                icon: const Icon(Icons.refresh, size: 12),
                label: const Text('Retry Sync', style: TextStyle(fontSize: 8)),
              ),

              const SizedBox(width: 7),

              OutlinedButton(
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF555B68),
                  side: BorderSide.none,
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                child: const Text('Dismiss', style: TextStyle(fontSize: 8)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _exportCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 14, 13, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EFFF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.code, color: Color(0xFF003BC4), size: 18),

          const SizedBox(width: 10),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Export Dart Definitions',
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Copy ThemeData and Component definitions for Flutter',
                  style: TextStyle(color: Color(0xFF555B68), fontSize: 8),
                ),
              ],
            ),
          ),

          ElevatedButton(
            onPressed: _copyDart,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF003BBB),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            child: const Text('Copy Dart', style: TextStyle(fontSize: 8)),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SMALL BADGE
  // ============================================================

  Widget _smallBadge(String text, Color bg, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: TextStyle(color: foreground, fontSize: 8)),
    );
  }

  // ============================================================
  // COPY ACTION
  // ============================================================

  void _copyDart() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Dart definitions copied.')));
  }
}
