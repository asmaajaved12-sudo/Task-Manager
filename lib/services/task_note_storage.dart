import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class TaskNoteStorage {
  static const String _key = 'taskNotesV1';

  // ============================================================
  // READ RAW
  // ============================================================

  static Future<Map<int, String>> _readRaw() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? raw = prefs.getString(_key);

    if (raw == null || raw.trim().isEmpty) {
      return {};
    }

    try {
      final dynamic decoded = jsonDecode(raw);

      if (decoded is! Map) {
        return {};
      }

      final Map<int, String> result = {};

      for (final MapEntry<dynamic, dynamic> entry in decoded.entries) {
        final int? taskId = int.tryParse(entry.key.toString());

        if (taskId == null) {
          continue;
        }

        final String note = entry.value?.toString() ?? '';

        if (note.trim().isNotEmpty) {
          result[taskId] = note;
        }
      }

      return result;
    } catch (_) {
      return {};
    }
  }

  // ============================================================
  // WRITE RAW
  // ============================================================

  static Future<void> _writeRaw(Map<int, String> notes) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final Map<String, String> jsonMap = {};

    for (final MapEntry<int, String> entry in notes.entries) {
      final String text = entry.value.trim();

      if (text.isEmpty) {
        continue;
      }

      jsonMap[entry.key.toString()] = entry.value;
    }

    if (jsonMap.isEmpty) {
      await prefs.remove(_key);

      return;
    }

    await prefs.setString(_key, jsonEncode(jsonMap));
  }

  // ============================================================
  // GET ONE
  // ============================================================

  static Future<String> getNote(int taskId) async {
    final Map<int, String> notes = await _readRaw();

    return notes[taskId] ?? '';
  }

  // ============================================================
  // SAVE ONE
  // ============================================================

  static Future<void> saveNote(int taskId, String note) async {
    final Map<int, String> notes = await _readRaw();

    if (note.trim().isEmpty) {
      notes.remove(taskId);
    } else {
      notes[taskId] = note;
    }

    await _writeRaw(notes);
  }


  // DELETE ONE


  static Future<void> deleteNote(int taskId) async {
    final Map<int, String> notes = await _readRaw();

    notes.remove(taskId);

    await _writeRaw(notes);
  }


  // GET ALL


  static Future<Map<int, String>> getAllNotes() async {
    return _readRaw();
  }


  // REPLACE ALL


  static Future<void> replaceAll(Map<int, String> notes) async {
    await _writeRaw(notes);
  }


  // CLEAR ALL


  static Future<void> clearAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_key);
  }
}
