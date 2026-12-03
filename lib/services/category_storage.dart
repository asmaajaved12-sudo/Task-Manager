import 'package:shared_preferences/shared_preferences.dart';

class CategoryStorage {
  static const String _customCategoriesKey = 'customTaskCategories';

  static const List<String> defaultCategories = ['Work', 'Study', 'Personal'];

  // ============================================================
  // GET CUSTOM CATEGORIES
  // ============================================================

  static Future<List<String>> getCustomCategories() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> saved = prefs.getStringList(_customCategoriesKey) ?? [];

    final List<String> cleaned = [];

    for (final String item in saved) {
      final String value = item.trim();

      if (value.isEmpty) {
        continue;
      }

      final bool duplicate = cleaned.any(
        (existing) => existing.toLowerCase() == value.toLowerCase(),
      );

      final bool isDefault = defaultCategories.any(
        (existing) => existing.toLowerCase() == value.toLowerCase(),
      );

      if (!duplicate && !isDefault) {
        cleaned.add(value);
      }
    }

    return cleaned;
  }

  // ============================================================
  // GET ALL
  // ============================================================

  static Future<List<String>> getAllCategories() async {
    final List<String> custom = await getCustomCategories();

    return [...defaultCategories, ...custom];
  }

  // ============================================================
  // DEFAULT CHECK
  // ============================================================

  static bool isDefaultCategory(String category) {
    return defaultCategories.any(
      (item) => item.toLowerCase() == category.trim().toLowerCase(),
    );
  }

  // ============================================================
  // ADD
  // Returns null on success.
  // Returns error text on failure.
  // ============================================================

  static Future<String?> addCustomCategory(String name) async {
    final String value = name.trim();

    if (value.isEmpty) {
      return 'Category name cannot be empty.';
    }

    if (value.length > 25) {
      return 'Category name must be 25 characters or less.';
    }

    final List<String> all = await getAllCategories();

    final bool exists = all.any(
      (item) => item.toLowerCase() == value.toLowerCase(),
    );

    if (exists) {
      return 'This category already exists.';
    }

    final List<String> custom = await getCustomCategories();

    custom.add(value);

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(_customCategoriesKey, custom);

    return null;
  }

  // ============================================================
  // RENAME
  // ============================================================

  static Future<String?> renameCustomCategory({
    required String oldName,
    required String newName,
  }) async {
    if (isDefaultCategory(oldName)) {
      return 'Default categories cannot be renamed.';
    }

    final String value = newName.trim();

    if (value.isEmpty) {
      return 'Category name cannot be empty.';
    }

    if (value.length > 25) {
      return 'Category name must be 25 characters or less.';
    }

    final List<String> all = await getAllCategories();

    final bool duplicate = all.any(
      (item) =>
          item.toLowerCase() == value.toLowerCase() &&
          item.toLowerCase() != oldName.toLowerCase(),
    );

    if (duplicate) {
      return 'This category already exists.';
    }

    final List<String> custom = await getCustomCategories();

    final int index = custom.indexWhere(
      (item) => item.toLowerCase() == oldName.toLowerCase(),
    );

    if (index == -1) {
      return 'Category not found.';
    }

    custom[index] = value;

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(_customCategoriesKey, custom);

    return null;
  }

  // ============================================================
  // DELETE
  // ============================================================

  static Future<String?> deleteCustomCategory(String name) async {
    if (isDefaultCategory(name)) {
      return 'Default categories cannot be deleted.';
    }

    final List<String> custom = await getCustomCategories();

    custom.removeWhere((item) => item.toLowerCase() == name.toLowerCase());

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(_customCategoriesKey, custom);

    return null;
  }
}
