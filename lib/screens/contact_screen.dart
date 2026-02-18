import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:call_log/call_log.dart';
import 'package:permission_handler/permission_handler.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  List<Contact> _contacts = [];
  bool _loading = true;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _permissionDenied = false;
    });

    // Always request contact permission every time this screen loads.
    // Android shows the dialog when not yet granted; if permanently denied,
    // we prompt the user to open app settings.
    final contactStatus = await Permission.contacts.request();

    if (contactStatus.isPermanentlyDenied) {
      // Can't show dialog — user must enable from settings.
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E2E),
            title: const Text('Permission Required',
                style: TextStyle(color: Colors.white)),
            content: const Text(
              'Contact permission was permanently denied. Please enable it from App Settings.',
              style: TextStyle(color: Color(0xFFB8B8D4)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel',
                    style: TextStyle(color: Color(0xFF888899))),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  openAppSettings();
                },
                child: const Text('Open Settings',
                    style: TextStyle(color: Color(0xFF7C6FF7))),
              ),
            ],
          ),
        );
      }
      setState(() {
        _permissionDenied = true;
        _loading = false;
      });
      return;
    }

    if (!contactStatus.isGranted) {
      setState(() {
        _permissionDenied = true;
        _loading = false;
      });
      return;
    }

    final contacts = await FlutterContacts.getContacts(withProperties: true);

    _logContacts(contacts);
    await _logCallHistory();

    setState(() {
      _contacts = contacts;
      _loading = false;
    });
  }

  // ─── Contact Logger ───────────────────────────────────────────────────────
  void _logContacts(List<Contact> contacts) {
    debugPrint('');
    debugPrint('╔══════════════════════════════════════════════╗');
    debugPrint('║           📒  SAVED CONTACTS                 ║');
    debugPrint('╠══════════════════════════════════════════════╣');
    debugPrint('║  Total: ${contacts.length} contacts found${' ' * (34 - contacts.length.toString().length)}║');
    debugPrint('╠══════════════════════════════════════════════╣');

    for (int i = 0; i < contacts.length; i++) {
      final c = contacts[i];
      final phones = c.phones.map((p) => _maskPhone(p.number)).join(' | ');
      debugPrint('║  #${(i + 1).toString().padRight(4)} ${_maskName(c.displayName)}');
      debugPrint('║        📱 ${phones.isNotEmpty ? phones : "No number"}');
      if (i < contacts.length - 1) {
        debugPrint('║  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·');
      }
    }

    debugPrint('╚══════════════════════════════════════════════╝');
    debugPrint('');
  }

  // ─── Call Log Logger ──────────────────────────────────────────────────────
  Future<void> _logCallHistory() async {
    // Request call log & phone permissions only once:
    // if already granted → proceed; if permanently denied → skip;
    // if undetermined/denied → request once and check result.
    final current = await Permission.phone.status;
    if (current.isPermanentlyDenied) {
      debugPrint('╔══════════════════════════════════════════════╗');
      debugPrint('║   📵  CALL LOG — PERMISSION PERM. DENIED    ║');
      debugPrint('╚══════════════════════════════════════════════╝');
      return;
    }
    if (!current.isGranted) {
      final result = await Permission.phone.request();
      if (!result.isGranted) {
        debugPrint('');
        debugPrint('╔══════════════════════════════════════════════╗');
        debugPrint('║         📵  CALL LOG — PERMISSION DENIED     ║');
        debugPrint('╚══════════════════════════════════════════════╝');
        debugPrint('');
        return;
      }
    }

    final Iterable<CallLogEntry> logs = await CallLog.get();
    final list = logs.take(100).toList();

    debugPrint('');
    debugPrint('╔══════════════════════════════════════════════╗');
    debugPrint('║           📞  CALL HISTORY LOGS              ║');
    debugPrint('╠══════════════════════════════════════════════╣');
    debugPrint('║  Showing: ${list.length} of ${logs.length} calls${' ' * (28 - list.length.toString().length - logs.length.toString().length)}║');
    debugPrint('╠══════════════════════════════════════════════╣');

    for (int i = 0; i < list.length; i++) {
      final log = list[i];

      final typeIcon  = _callTypeIcon(log.callType);
      final typeLabel = _callTypeLabel(log.callType);
      final duration  = _formatDuration(log.duration ?? 0);
      final dateTime  = _formatTimestamp(log.timestamp ?? 0);
      final name      = (log.name != null && log.name!.isNotEmpty)
          ? _maskName(log.name!)
          : 'Unknown';
      final number    = log.number != null
          ? _maskPhone(log.number!)
          : 'N/A';

      debugPrint('║');
      debugPrint('║  #${i + 1}  $typeIcon $typeLabel');
      debugPrint('║      👤 Name    : $name');
      debugPrint('║      📱 Number  : $number');
      debugPrint('║      ⏱ Duration : $duration');
      debugPrint('║      🕐 Date     : $dateTime');
      if (i < list.length - 1) {
        debugPrint('║  ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─');
      }
    }

    debugPrint('║');
    debugPrint('╚══════════════════════════════════════════════╝');
    debugPrint('');
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  String _callTypeIcon(CallType? type) {
    switch (type) {
      case CallType.incoming:        return '📲';
      case CallType.outgoing:        return '📤';
      case CallType.missed:          return '📵';
      case CallType.rejected:        return '🚫';
      case CallType.blocked:         return '🔒';
      case CallType.voiceMail:       return '📩';
      default:                       return '❓';
    }
  }

  String _callTypeLabel(CallType? type) {
    switch (type) {
      case CallType.incoming:        return 'INCOMING ';
      case CallType.outgoing:        return 'OUTGOING ';
      case CallType.missed:          return 'MISSED   ';
      case CallType.rejected:        return 'REJECTED ';
      case CallType.blocked:         return 'BLOCKED  ';
      case CallType.voiceMail:       return 'VOICEMAIL';
      default:                       return 'UNKNOWN  ';
    }
  }

  String _formatDuration(int seconds) {
    if (seconds == 0) return '0 sec';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    final parts = <String>[];
    if (h > 0) parts.add('${h}h');
    if (m > 0) parts.add('${m}m');
    if (s > 0) parts.add('${s}s');
    return parts.join(' ');
  }

  String _formatTimestamp(int milliseconds) {
    if (milliseconds == 0) return 'N/A';
    final dt = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    final hour   = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm   = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}  $hour:$minute $ampm';
  }

  // Show only first 2 characters, rest as *
  String _maskName(String name) {
    if (name.isEmpty) return '??';
    final trimmed = name.trim();
    if (trimmed.length <= 2) return trimmed;
    return '${trimmed.substring(0, 2)}${'*' * (trimmed.length - 2)}';
  }

  // Show only first 2 digits, rest as *
  String _maskPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '—';
    if (digits.length <= 2) return digits;
    return '${digits.substring(0, 2)}${'*' * (digits.length - 2)}';
  }

  // Stable avatar color based on name
  Color _avatarColor(String name) {
    const colors = [
      Color(0xFF7C6FF7),
      Color(0xFFFF6B9D),
      Color(0xFF43C6AC),
      Color(0xFFFF9F43),
      Color(0xFF54A0FF),
      Color(0xFFED4C67),
      Color(0xFF9B59B6),
      Color(0xFF1ABC9C),
    ];
    if (name.isEmpty) return colors[0];
    return colors[name.codeUnitAt(0) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Contacts',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF7C6FF7), Color(0xFF4E3FBF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _loadContacts,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(
                color: Color(0xFF7C6FF7),
                strokeWidth: 3,
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Loading contacts...',
              style: TextStyle(color: Color(0xFFB8B8D4), fontSize: 15),
            ),
          ],
        ),
      );
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF7C6FF7), width: 2),
                ),
                child: const Icon(
                  Icons.contacts_rounded,
                  size: 48,
                  color: Color(0xFF7C6FF7),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Permission Required',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Allow access to contacts so we can display your saved phone numbers.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.55),
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _loadContacts,
                  icon: const Icon(Icons.lock_open_rounded, size: 20),
                  label: const Text(
                    'Grant Permission',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C6FF7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 8,
                    shadowColor: const Color(0xFF7C6FF7).withOpacity(0.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_contacts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off_rounded,
              size: 72,
              color: const Color(0xFF7C6FF7).withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'No contacts found',
              style: TextStyle(
                color: Color(0xFFB8B8D4),
                fontSize: 17,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Count banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: const BoxDecoration(
            color: Color(0xFF1A1A2E),
            border: Border(
              bottom: BorderSide(color: Color(0xFF2A2A3E), width: 1),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.people_rounded, color: Color(0xFF7C6FF7), size: 16),
              const SizedBox(width: 8),
              Text(
                '${_contacts.length} contacts  •  Numbers are masked for privacy',
                style: const TextStyle(
                  color: Color(0xFF888899),
                  fontSize: 12,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
        // Contact list
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _contacts.length,
            separatorBuilder: (context, index) => const Divider(
              color: Color(0xFF2A2A3E),
              height: 1,
              indent: 80,
              endIndent: 20,
            ),
            itemBuilder: (context, index) {
              final contact = _contacts[index];
              final name = contact.displayName;
              final phone = contact.phones.isNotEmpty
                  ? contact.phones.first.number
                  : '';

              final avatarColor = _avatarColor(name);
              final initials = name.length >= 2
                  ? name.substring(0, 2).toUpperCase()
                  : name.toUpperCase();

              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: avatarColor.withOpacity(0.2),
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: avatarColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                title: Text(
                  _maskName(name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    letterSpacing: 0.2,
                  ),
                ),
                subtitle: phone.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.phone_rounded,
                              size: 13,
                              color: Color(0xFF7C6FF7),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _maskPhone(phone),
                              style: const TextStyle(
                                color: Color(0xFFAAAAAA),
                                fontSize: 13,
                                letterSpacing: 1.5,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      )
                    : const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'No number',
                          style: TextStyle(
                            color: Color(0xFF555566),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                trailing: const Icon(
                  Icons.lock_rounded,
                  size: 14,
                  color: Color(0xFF444455),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
