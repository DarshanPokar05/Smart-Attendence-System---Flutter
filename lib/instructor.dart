import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'storage.dart';

class InstructorScreen extends StatefulWidget {
  final String instructorName;
  const InstructorScreen({super.key, required this.instructorName});
  @override
  State<InstructorScreen> createState() => _InstructorScreenState();
}

class _InstructorScreenState extends State<InstructorScreen> {
  final _sessionNameCtrl = TextEditingController();
  String? _qrData;
  DateTime? _expiry;
  Map<String, dynamic>? _activeSession;
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _liveRecords = [];
  Timer? _liveTimer;
  bool _gpsLoading = false;
  int _tab = 0;

  @override
  void dispose() {
    _liveTimer?.cancel();
    _sessionNameCtrl.dispose();
    super.dispose();
  }

  Future<Position?> _getGPS() async {
    if (kIsWeb) return null;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (_) {
      return null;
    }
  }

  Future<void> _startSession() async {
    final name = _sessionNameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a session name first')));
      return;
    }
    setState(() => _gpsLoading = true);
    final pos = await _getGPS();
    setState(() => _gpsLoading = false);

    final now = DateTime.now();
    final expiry = now.add(const Duration(seconds: 60));
    final session = {
      'id': 'S${now.millisecondsSinceEpoch}${Random().nextInt(999)}',
      'name': name,
      'instructorId': widget.instructorName,
      'createdAt': now.millisecondsSinceEpoch,
      'expiresAt': expiry.millisecondsSinceEpoch,
      'lat': pos?.latitude ?? 0.0,
      'lng': pos?.longitude ?? 0.0,
    };
    final payload = jsonEncode({
      'sessionId': session['id'],
      'sessionName': session['name'],
      'expiry': session['expiresAt'],
      'lat': session['lat'],
      'lng': session['lng'],
    });

    await AppStorage.saveSession(session);
    setState(() {
      _qrData = payload;
      _expiry = expiry;
      _activeSession = session;
      _liveRecords = [];
    });

    Future.delayed(const Duration(seconds: 61), () {
      if (mounted) setState(() => _qrData = null);
    });

    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_activeSession == null || !mounted) return;
      final recs = await AppStorage.recordsForSession(_activeSession!['id'] as String);
      if (mounted) setState(() => _liveRecords = recs);
    });
  }

  void _endSession() {
    _liveTimer?.cancel();
    setState(() {
      _qrData = null;
      _activeSession = null;
      _liveRecords = [];
      _sessionNameCtrl.clear();
    });
  }

  Future<void> _loadSessions() async {
    final s = await AppStorage.loadSessions();
    setState(() => _sessions = s.reversed.toList());
  }

  void _showSessionDetail(Map<String, dynamic> session) async {
    final records = await AppStorage.recordsForSession(session['id'] as String);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, ctrl) {
            return Column(children: [
              const SizedBox(height: 8),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  const Icon(Icons.class_, color: Colors.indigo),
                  const SizedBox(width: 8),
                  Expanded(child: Text(session['name'] as String,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                ]),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  const SizedBox(width: 32),
                  Text('${records.length} attendees · ${session['instructorId']}',
                      style: const TextStyle(color: Colors.grey)),
                ]),
              ),
              const Divider(height: 24),
              Expanded(
                child: records.isEmpty
                    ? const Center(child: Text('No students attended this session.'))
                    : ListView.builder(
                        controller: ctrl,
                        itemCount: records.length,
                        itemBuilder: (_, i) {
                          final r = records[i];
                          final ts = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int).toLocal();
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.indigo.shade50,
                              child: Text(
                                (r['studentName'] as String? ?? 'S')[0].toUpperCase(),
                                style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.bold),
                              ),
                            ),
                            title: Text(r['studentName'] as String? ?? r['studentId'] as String),
                            subtitle: Text(r['studentId'] as String),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(r['synced'] == true ? Icons.cloud_done : Icons.cloud_off,
                                  size: 16, color: r['synced'] == true ? Colors.green : Colors.orange),
                              const SizedBox(width: 4),
                              Text(ts.toString().substring(11, 16),
                                  style: const TextStyle(fontSize: 12)),
                            ]),
                          );
                        },
                      ),
              ),
            ]);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Prof. ${widget.instructorName}'),
          bottom: TabBar(
            tabs: const [Tab(text: 'Generate QR'), Tab(text: 'My Sessions')],
            onTap: (i) {
              setState(() => _tab = i);
              if (i == 1) _loadSessions();
            },
          ),
        ),
        body: _tab == 0 ? _buildGenerate() : _buildSessions(),
      ),
    );
  }

  Widget _buildGenerate() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        if (_qrData == null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                TextField(
                  controller: _sessionNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Session Name',
                    hintText: 'e.g. CS101 – Lecture 3',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.class_),
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  const Icon(Icons.info_outline, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      kIsWeb
                          ? 'Running on web — GPS will be skipped. Use mobile for full GPS validation.'
                          : 'Your GPS location will be embedded in the QR. Students must be within 100m.',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                if (_gpsLoading)
                  const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Text('Getting GPS location…'),
                  ])
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.qr_code),
                      label: const Text('Start Session & Generate QR'),
                      onPressed: _startSession,
                    ),
                  ),
              ]),
            ),
          ),
        ] else ...[
          Card(
            color: Colors.indigo.shade50,
            child: ListTile(
              leading: const Icon(Icons.cast_for_education, color: Colors.indigo),
              title: Text(_activeSession?['name'] as String? ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Session active — share QR with students'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                QrImageView(data: _qrData!, size: 220),
                const SizedBox(height: 12),
                _CountdownTimer(expiry: _expiry!),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.people, color: Colors.green),
                const SizedBox(width: 10),
                Text(
                  '${_liveRecords.length} student(s) marked attendance',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                ),
                if (_liveRecords.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ]),
            ),
          ),
          if (_liveRecords.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: _liveRecords.map((r) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_circle, color: Colors.green, size: 20),
                  title: Text(r['studentName'] as String? ?? r['studentId'] as String),
                  subtitle: Text(r['studentId'] as String),
                  trailing: Text(
                    DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int)
                        .toLocal().toString().substring(11, 19),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                )).toList(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('End Session'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: _endSession,
          ),
        ],
      ]),
    );
  }

  Widget _buildSessions() {
    if (_sessions.isEmpty) {
      return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.class_outlined, size: 64, color: Colors.grey),
        SizedBox(height: 12),
        Text('No sessions yet.'),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _sessions.length,
      itemBuilder: (_, i) {
        final s = _sessions[i];
        final dt = DateTime.fromMillisecondsSinceEpoch(s['createdAt'] as int).toLocal();
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: ListTile(
            leading: CircleAvatar(
                backgroundColor: Colors.indigo.shade50,
                child: const Icon(Icons.class_, color: Colors.indigo)),
            title: Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${dt.toString().substring(0, 16)} · ${s['instructorId']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showSessionDetail(s),
          ),
        );
      },
    );
  }
}

class _CountdownTimer extends StatefulWidget {
  final DateTime expiry;
  const _CountdownTimer({required this.expiry});
  @override
  State<_CountdownTimer> createState() => _CountdownTimerState();
}

class _CountdownTimerState extends State<_CountdownTimer> {
  late int _secs;
  @override
  void initState() { super.initState(); _tick(); }
  void _tick() {
    if (!mounted) return;
    setState(() => _secs = widget.expiry.difference(DateTime.now()).inSeconds.clamp(0, 60));
    if (_secs > 0) Future.delayed(const Duration(seconds: 1), _tick);
  }
  @override
  Widget build(BuildContext context) {
    final expired = _secs == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: expired ? Colors.red.shade50 : _secs < 15 ? Colors.orange.shade50 : Colors.green.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(expired ? Icons.timer_off : Icons.timer,
            color: expired ? Colors.red : _secs < 15 ? Colors.orange : Colors.green, size: 18),
        const SizedBox(width: 6),
        Text(
          expired ? 'QR Expired' : 'Expires in $_secs s',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: expired ? Colors.red : _secs < 15 ? Colors.orange : Colors.green,
          ),
        ),
      ]),
    );
  }
}
