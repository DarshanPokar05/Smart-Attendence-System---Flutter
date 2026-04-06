import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'storage.dart';

class StudentScreen extends StatefulWidget {
  final String studentId, studentName;
  const StudentScreen({super.key, required this.studentId, required this.studentName});
  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  bool _scanning = false;
  String _status = '';
  bool _processing = false;
  int _tab = 0;
  List<Map<String, dynamic>> _history = [];
  int _pendingCount = 0;

  Future<Position?> _getGPS() async {
    if (kIsWeb) return null;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleScan(String raw) async {
    if (_processing) return;
    setState(() { _processing = true; _status = '⏳ Validating…'; });
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;

      // ── 1. Check expiry ──────────────────────────────────
      final expiry = DateTime.fromMillisecondsSinceEpoch(data['expiry'] as int);
      if (DateTime.now().isAfter(expiry)) {
        setState(() => _status = '❌ QR code has expired. Ask instructor to regenerate.');
        return;
      }

      // ── 2. Check duplicate ───────────────────────────────
      final isDup = await AppStorage.isDuplicate(widget.studentId, data['sessionId'] as String);
      if (isDup) {
        setState(() => _status = '⚠️ You already marked attendance for this session.');
        return;
      }

      // ── 3. GPS validation ────────────────────────────────
      final pos = await _getGPS();
      bool inRange = kIsWeb; // skip on web
      double? dist;

      if (!kIsWeb) {
        if (pos == null) {
          setState(() => _status = '❌ Cannot get your location. Please enable GPS and try again.');
          return;
        }
        final refLat = (data['lat'] as num).toDouble();
        final refLng = (data['lng'] as num).toDouble();
        // If instructor had no GPS (0,0 fallback), skip strict check
        if (refLat == 0.0 && refLng == 0.0) {
          inRange = true;
        } else {
          dist = Geolocator.distanceBetween(pos.latitude, pos.longitude, refLat, refLng);
          inRange = dist < 100;
        }
      }

      if (!inRange) {
        final d = dist?.toStringAsFixed(0) ?? '?';
        setState(() => _status = '❌ Too far from class (${d}m away). Must be within 100m.');
        return;
      }

      // ── 4. Save record ────────────────────────────────────
      final record = {
        'studentId': widget.studentId,
        'studentName': widget.studentName,
        'sessionId': data['sessionId'],
        'sessionName': data['sessionName'] ?? 'Session',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'lat': pos?.latitude ?? 0.0,
        'lng': pos?.longitude ?? 0.0,
        'synced': false,
      };
      await AppStorage.saveRecord(record);
      setState(() {
        _status = '✅ Attendance marked for "${data['sessionName']}"!';
        _scanning = false;
      });
    } catch (e) {
      setState(() => _status = '❌ Invalid QR code. Make sure to scan the correct code.');
    } finally {
      setState(() => _processing = false);
    }
  }

  Future<void> _loadHistory() async {
    final recs = await AppStorage.recordsForStudent(widget.studentId);
    final pending = recs.where((r) => r['synced'] == false).length;
    setState(() {
      _history = recs.reversed.toList();
      _pendingCount = pending;
    });
  }

  Future<void> _syncAll() async {
    await AppStorage.syncPending();
    await _loadHistory();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ All records synced to server!'), backgroundColor: Colors.green));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.studentName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('ID: ${widget.studentId}', style: const TextStyle(fontSize: 12)),
          ]),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Scan QR'),
              Tab(text: _pendingCount > 0 ? 'History  •  $_pendingCount pending' : 'History'),
            ],
            onTap: (i) { setState(() => _tab = i); if (i == 1) _loadHistory(); },
          ),
        ),
        body: _tab == 0 ? _buildScan() : _buildHistory(),
      ),
    );
  }

  Widget _buildScan() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        if (_status.isNotEmpty) _StatusBanner(status: _status),
        const SizedBox(height: 12),
        if (_scanning)
          kIsWeb
            ? Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.phone_android, size: 72, color: Colors.grey),
                const SizedBox(height: 16),
                const Text('Camera scanner not available on web.',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                const Text('Please run the app on an Android or iOS device.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                OutlinedButton(onPressed: () => setState(() => _scanning = false), child: const Text('Go Back')),
              ])))
            : Expanded(child: Column(children: [
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(children: [
                    MobileScanner(
                      onDetect: (capture) {
                        final barcode = capture.barcodes.firstOrNull;
                        if (barcode?.rawValue != null) _handleScan(barcode!.rawValue!);
                      },
                    ),
                    if (_processing)
                      Container(
                        color: Colors.black54,
                        child: const Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text('Validating…', style: TextStyle(color: Colors.white)),
                          ]),
                        ),
                      ),
                    Positioned(bottom: 12, left: 0, right: 0, child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                        child: const Text('Point camera at the QR code',
                            style: TextStyle(color: Colors.white, fontSize: 13)),
                      ),
                    )),
                  ]),
                )),
                const SizedBox(height: 12),
                TextButton.icon(
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Cancel Scan'),
                  onPressed: () => setState(() => _scanning = false),
                ),
              ]))
        else
          Column(children: [
            SizedBox(width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan QR Code'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
                onPressed: () => setState(() { _scanning = true; _status = ''; }),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              color: Colors.grey.shade50,
              child: Padding(padding: const EdgeInsets.all(16), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.info_outline, color: Colors.indigo.shade400, size: 18),
                    const SizedBox(width: 8),
                    const Text('How attendance marking works', style: TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  const Divider(height: 16),
                  _Step(number: '1', text: 'Instructor generates a session QR code'),
                  _Step(number: '2', text: 'Scan within the 60-second validity window'),
                  _Step(number: '3', text: 'You must be within 100m of the classroom'),
                  _Step(number: '4', text: 'Each student can only scan once per session'),
                ],
              )),
            ),
          ]),
      ]),
    );
  }

  Widget _buildHistory() {
    if (_history.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.history_edu, size: 72, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        const Text('No attendance records yet.', style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 6),
        const Text('Scan a session QR to mark your first attendance.', style: TextStyle(fontSize: 12, color: Colors.grey)),
      ]));
    }
    return Column(children: [
      if (_pendingCount > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Card(
            color: Colors.orange.shade50,
            child: ListTile(
              leading: const Icon(Icons.cloud_off, color: Colors.orange),
              title: Text('$_pendingCount record(s) pending sync', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Marked offline — not yet uploaded to server'),
              trailing: FilledButton.tonal(
                onPressed: _syncAll,
                child: const Text('Sync'),
              ),
            ),
          ),
        ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: _history.length,
          itemBuilder: (_, i) {
            final r = _history[i];
            final dt = DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int).toLocal();
            final synced = r['synced'] == true;
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: synced ? Colors.green.shade100 : Colors.orange.shade100,
                  child: Icon(synced ? Icons.cloud_done : Icons.cloud_off,
                      color: synced ? Colors.green : Colors.orange, size: 20),
                ),
                title: Text(r['sessionName'] as String? ?? r['sessionId'] as String,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(dt.toString().substring(0, 16)),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: synced ? Colors.green.shade100 : Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(synced ? 'Synced' : 'Pending',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold,
                          color: synced ? Colors.green.shade700 : Colors.orange.shade700)),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _StatusBanner extends StatelessWidget {
  final String status;
  const _StatusBanner({required this.status});
  @override
  Widget build(BuildContext context) {
    final isOk = status.startsWith('✅');
    final isWarn = status.startsWith('⚠️');
    final color = isOk ? Colors.green : isWarn ? Colors.orange : Colors.red;
    return Card(
      color: color.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(isOk ? Icons.check_circle : isWarn ? Icons.warning_rounded : Icons.error_outline,
              color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(status, style: TextStyle(color: color.shade800, fontWeight: FontWeight.w500))),
        ]),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final String number, text;
  const _Step({required this.number, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Container(width: 22, height: 22,
        decoration: BoxDecoration(color: Colors.indigo, borderRadius: BorderRadius.circular(11)),
        child: Center(child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
    ]),
  );
}
