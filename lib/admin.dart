import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'storage.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await AppStorage.loadSessions();
    final r = await AppStorage.loadRecords();
    setState(() { _sessions = s; _records = r; _loading = false; });
  }

  int _countForSession(String sid) => _records.where((r) => r['sessionId'] == sid).length;

  double get _avgAttendance {
    if (_sessions.isEmpty) return 0;
    final total = _sessions.fold<int>(0, (sum, s) => sum + _countForSession(s['id'] as String));
    return total / _sessions.length;
  }

  Set<String> get _uniqueStudents => _records.map((r) => r['studentId'] as String).toSet();
  int get _syncedCount => _records.where((r) => r['synced'] == true).length;
  int get _pendingCount => _records.length - _syncedCount;

  int get _maxCount {
    if (_sessions.isEmpty) return 1;
    return _sessions.fold<int>(1, (m, s) {
      final c = _countForSession(s['id'] as String);
      return c > m ? c : m;
    });
  }

  void _showReport() {
    final buf = StringBuffer();
    buf.writeln('═══════════════════════════════════════');
    buf.writeln('        EDUTRACK ATTENDANCE REPORT      ');
    buf.writeln('═══════════════════════════════════════');
    buf.writeln('Generated: ${DateTime.now().toLocal().toString().substring(0, 16)}');
    buf.writeln('');
    buf.writeln('SUMMARY');
    buf.writeln('───────────────────────────────────────');
    buf.writeln('Total Sessions    : ${_sessions.length}');
    buf.writeln('Unique Students   : ${_uniqueStudents.length}');
    buf.writeln('Total Records     : ${_records.length}');
    buf.writeln('Synced Records    : $_syncedCount');
    buf.writeln('Pending Sync      : $_pendingCount');
    buf.writeln('Avg/Session       : ${_avgAttendance.toStringAsFixed(1)}');
    buf.writeln('');
    buf.writeln('SESSION BREAKDOWN');
    buf.writeln('───────────────────────────────────────');
    for (final s in _sessions) {
      final count = _countForSession(s['id'] as String);
      final dt = DateTime.fromMillisecondsSinceEpoch(s['createdAt'] as int).toLocal();
      buf.writeln('${s['name'].toString().padRight(25)} ${dt.toString().substring(0, 16)}  $count student(s)');
    }
    buf.writeln('');
    buf.writeln('ATTENDANCE RECORDS (latest 100)');
    buf.writeln('───────────────────────────────────────');
    for (final r in _records.reversed.take(100)) {
      final dt = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int).toLocal();
      final sync = r['synced'] == true ? '✓' : '○';
      buf.writeln('$sync ${(r['studentName'] as String).padRight(20)} ${(r['studentId'] as String).padRight(10)} ${r['sessionName']}  ${dt.toString().substring(0, 16)}');
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.summarize, color: Colors.indigo),
          SizedBox(width: 8),
          Text('Attendance Report'),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: SingleChildScrollView(
            child: SelectableText(buf.toString(),
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: buf.toString()));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Report copied to clipboard!')));
            },
          ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  void _clearData() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('⚠️ Clear All Data?'),
        content: const Text('This will permanently delete all sessions and attendance records. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await AppStorage.clearAll();
              if (mounted) Navigator.pop(context);
              _load();
            },
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _load),
          IconButton(icon: const Icon(Icons.summarize), tooltip: 'Export Report', onPressed: _showReport),
          IconButton(
            icon: const Icon(Icons.delete_forever),
            tooltip: 'Clear All Data',
            color: Colors.red,
            onPressed: _clearData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [

          // ── STAT CARDS ────────────────────────────────────────
          Row(children: [
            _StatCard(label: 'Sessions', value: '${_sessions.length}', icon: Icons.class_, color: Colors.indigo),
            const SizedBox(width: 8),
            _StatCard(label: 'Students', value: '${_uniqueStudents.length}', icon: Icons.people, color: Colors.teal),
            const SizedBox(width: 8),
            _StatCard(label: 'Avg / Session', value: _avgAttendance.toStringAsFixed(1), icon: Icons.bar_chart, color: Colors.orange),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _StatCard(label: 'Records', value: '${_records.length}', icon: Icons.list_alt, color: Colors.blue),
            const SizedBox(width: 8),
            _StatCard(label: 'Synced', value: '$_syncedCount', icon: Icons.cloud_done, color: Colors.green),
            const SizedBox(width: 8),
            _StatCard(label: 'Pending', value: '$_pendingCount', icon: Icons.cloud_off, color: Colors.amber),
          ]),
          const SizedBox(height: 20),

          // ── BAR CHART ─────────────────────────────────────────
          if (_sessions.isNotEmpty) ...[
            const Text('Attendance per Session', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
                child: SizedBox(
                  height: 220,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: (_maxCount + 2).toDouble(),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          tooltipRoundedRadius: 8,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                            '${_sessions[groupIndex]['name']}\n',
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            children: [TextSpan(
                              text: '${rod.toY.toInt()} students',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            )],
                          ),
                        ),
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(sideTitles: SideTitles(
                          showTitles: true, reservedSize: 28,
                          getTitlesWidget: (v, _) => Text('${v.toInt()}', style: const TextStyle(fontSize: 11)),
                        )),
                        bottomTitles: AxisTitles(sideTitles: SideTitles(
                          showTitles: true, reservedSize: 30,
                          getTitlesWidget: (v, _) {
                            final idx = v.toInt();
                            if (idx < 0 || idx >= _sessions.length) return const SizedBox();
                            final name = _sessions[idx]['name'] as String;
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(name.length > 8 ? '${name.substring(0, 8)}…' : name,
                                  style: const TextStyle(fontSize: 10)),
                            );
                          },
                        )),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(color: Colors.grey.shade200),
                      ),
                      barGroups: _sessions.asMap().entries.map((e) => BarChartGroupData(
                        x: e.key,
                        barRods: [BarChartRodData(
                          toY: _countForSession(e.value['id'] as String).toDouble(),
                          gradient: const LinearGradient(
                            colors: [Colors.indigoAccent, Colors.indigo],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                          width: 24,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        )],
                      )).toList(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ── SESSION TABLE ─────────────────────────────────────
          Row(children: [
            const Text('Sessions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Spacer(),
            Text('${_sessions.length} total', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ]),
          const SizedBox(height: 8),
          if (_sessions.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(24),
                child: Center(child: Text('No sessions yet. Instructor needs to create a session.'))))
          else
            ...(_sessions.reversed.map((s) {
              final count = _countForSession(s['id'] as String);
              final dt = DateTime.fromMillisecondsSinceEpoch(s['createdAt'] as int).toLocal();
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.indigo.shade50,
                    child: const Icon(Icons.class_, color: Colors.indigo, size: 20),
                  ),
                  title: Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${dt.toString().substring(0, 16)} · ${s['instructorId']}'),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$count', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.indigo)),
                    const Text('students', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  ]),
                ),
              );
            })),

          const SizedBox(height: 20),

          // ── RECENT RECORDS ────────────────────────────────────
          Row(children: [
            const Text('Recent Attendance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Spacer(),
            Text('${_records.length} total', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ]),
          const SizedBox(height: 8),
          if (_records.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(24),
                child: Center(child: Text('No attendance records yet.'))))
          else
            ...(_records.reversed.take(50).map((r) {
              final dt = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int).toLocal();
              final synced = r['synced'] == true;
              return ListTile(
                dense: true,
                leading: Icon(synced ? Icons.cloud_done : Icons.cloud_off,
                    color: synced ? Colors.green : Colors.orange, size: 20),
                title: Text('${r['studentName']} · ${r['studentId']}',
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                subtitle: Text('${r['sessionName']} · ${dt.toString().substring(0, 16)}',
                    style: const TextStyle(fontSize: 12)),
              );
            })),

          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _StatCard({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      elevation: 0,
      color: color.withOpacity(0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
        ]),
      ),
    ),
  );
}
