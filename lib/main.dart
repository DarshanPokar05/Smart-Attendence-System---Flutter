import 'package:flutter/material.dart';
import 'instructor.dart';
import 'student.dart';
import 'admin.dart';

void main() => runApp(const AttendanceApp());

class AttendanceApp extends StatelessWidget {
  const AttendanceApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EduTrack Attendance',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _goAsAdmin(BuildContext context) {
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('🔐 Admin Access'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Enter PIN (default: 1234)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (pinCtrl.text.trim() == '1234') {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen()));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('❌ Wrong PIN'), backgroundColor: Colors.red));
              }
            },
            child: const Text('Enter'),
          ),
        ],
      ),
    );
  }

  void _goAsInstructor(BuildContext context) {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('👤 Instructor Login'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => InstructorScreen(instructorName: name),
              ));
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  void _goAsStudent(BuildContext context) {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('🎓 Student Login'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: idCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Student ID', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final id = idCtrl.text.trim();
              final name = nameCtrl.text.trim();
              if (id.isEmpty || name.isEmpty) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => StudentScreen(studentId: id, studentName: name),
              ));
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 32),
            Row(children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Colors.indigo, Colors.indigoAccent]),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.school, color: Colors.white, size: 34),
              ),
              const SizedBox(width: 16),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('EduTrack', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                Text('Smart Attendance System', style: TextStyle(color: Colors.grey, fontSize: 13)),
              ]),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(children: [
                Icon(Icons.verified_user, size: 16, color: Colors.indigo),
                SizedBox(width: 8),
                Text('GPS-validated · Anti-proxy · Offline sync', style: TextStyle(fontSize: 12, color: Colors.indigo)),
              ]),
            ),
            const SizedBox(height: 40),
            const Text('Select your role', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            _RoleCard(
              icon: Icons.admin_panel_settings,
              title: 'Admin',
              subtitle: 'Dashboard · Analytics · Reports',
              color: Colors.deepPurple,
              onTap: () => _goAsAdmin(context),
            ),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.cast_for_education,
              title: 'Instructor',
              subtitle: 'Generate QR codes · Manage sessions',
              color: Colors.indigo,
              onTap: () => _goAsInstructor(context),
            ),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.qr_code_scanner,
              title: 'Student',
              subtitle: 'Scan QR · View attendance history',
              color: Colors.teal,
              onTap: () => _goAsStudent(context),
            ),
            const Spacer(),
            const Center(
              child: Text('EduTrack Systems v1.0', style: TextStyle(color: Colors.grey, fontSize: 12)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color color;
  final VoidCallback onTap;
  const _RoleCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withOpacity(0.25), width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            ])),
            Icon(Icons.arrow_forward_ios, color: color.withOpacity(0.6), size: 16),
          ]),
        ),
      ),
    );
  }
}
