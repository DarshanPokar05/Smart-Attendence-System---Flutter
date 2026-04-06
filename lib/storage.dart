import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AppStorage {
  static const _sessionsKey = 'sessions';
  static const _recordsKey = 'attendance';

  static Future<List<Map<String, dynamic>>> loadSessions() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_sessionsKey) ?? [])
        .map((e) => jsonDecode(e) as Map<String, dynamic>)
        .toList();
  }

  static Future<void> saveSession(Map<String, dynamic> session) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_sessionsKey) ?? [];
    list.add(jsonEncode(session));
    await prefs.setStringList(_sessionsKey, list);
  }

  static Future<List<Map<String, dynamic>>> loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_recordsKey) ?? [])
        .map((e) => jsonDecode(e) as Map<String, dynamic>)
        .toList();
  }

  static Future<void> saveRecord(Map<String, dynamic> record) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_recordsKey) ?? [];
    list.add(jsonEncode(record));
    await prefs.setStringList(_recordsKey, list);
  }

  static Future<void> syncPending() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_recordsKey) ?? [];
    final updated = list.map((e) {
      final m = jsonDecode(e) as Map<String, dynamic>;
      m['synced'] = true;
      return jsonEncode(m);
    }).toList();
    await prefs.setStringList(_recordsKey, updated);
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionsKey);
    await prefs.remove(_recordsKey);
  }

  static Future<bool> isDuplicate(String studentId, String sessionId) async {
    final records = await loadRecords();
    return records.any((r) => r['studentId'] == studentId && r['sessionId'] == sessionId);
  }

  static Future<List<Map<String, dynamic>>> recordsForSession(String sessionId) async {
    final all = await loadRecords();
    return all.where((r) => r['sessionId'] == sessionId).toList();
  }

  static Future<List<Map<String, dynamic>>> recordsForStudent(String studentId) async {
    final all = await loadRecords();
    return all.where((r) => r['studentId'] == studentId).toList();
  }
}
