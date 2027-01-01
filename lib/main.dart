import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'core/app_theme.dart';
import 'services/coin_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
  } catch (_) {
    firebaseReady = false;
  }
  runApp(EthioMatchApp(firebaseReady: firebaseReady));
}

class EthioMatchApp extends StatelessWidget {
  const EthioMatchApp({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EthioMatch',
      debugShowCheckedModeBanner: false,
      theme: buildEthioMatchTheme(),
      home: EthioMatchHome(firebaseReady: firebaseReady),
    );
  }
}

class EthioMatchHome extends StatefulWidget {
  const EthioMatchHome({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  State<EthioMatchHome> createState() => _EthioMatchHomeState();
}

class _EthioMatchHomeState extends State<EthioMatchHome> {
  int _tabIndex = 0;
  int _coins = 100;
  String _userName = 'Selhadin';
  String _userBio = 'Addis Ababa • Music, coffee & good vibes';
  String _gender = 'Male';

  final ImagePicker _picker = ImagePicker();
  final List<File?> _photos = List<File?>.filled(6, null);

final List> _profiles = [
    {
      'name': 'Selam, 24',
      'city': 'Addis Ababa',
      'bio': 'Coffee lover, weekend hikes & live music.',
      'tag': 'Verified',
    },
    {
      'name': 'Hanna, 22',
      'city': 'Bahir Dar',
      'bio': 'Looking for genuine chats & party rooms.',
      'tag': 'Online',
    },
    {
      'name': 'Meron, 26',
      'city': 'Hawassa',
      'bio': 'Photographer & foodie.',
      'tag': 'VIP',
    },
  ];
  int _profileIndex = 0;

  final List<String> _likedBy = ['Selam (24)', 'Hanna (22)', 'Rahel (25)'];

  final Map<String, List>> _chats = {
    'Selam (24)': [
      {'me': false, 'text': 'Hi! Saw your profile on EthioMatch.'},
      {'me': true, 'text': 'Hey Selam! Welcome to the chat.'},
    ],
    'Hanna (22)': [
      {'me': false, 'text': 'Are you joining the party room tonight?'},
    ],
  };

  bool _isLive = false;
  String _activeRoom = 'Habesha Night Party';
  final List<String?> _partySeats = ['Host (You)', null, 'Miki', null];
  final List<String> _liveMessages = [
    'Welcome to Habesha Night Party!',
    'Miki joined Seat 3.',
  ];

  CoinService? get _coinService {
    if (!widget.firebaseReady) return null;
    return CoinService(FirebaseFirestore.instance);
  }

  @override
  void initState() {
    super.initState();
    _syncCoinsFromFirestore();
  }

  Future<void> _syncCoinsFromFirestore() async {
    final user = widget.firebaseReady ? FirebaseAuth.instance.currentUser : null;
    final service = _coinService;
    if (user == null || service == null) return;
    try {
      await service.ensureUserDoc(user.uid, user.email ?? 'user@ethiomatch.app');
      final snap = await service.userDoc(user.uid).get();
      final data = snap.data() as Map<String, dynamic>?;
      final remoteCoins = data?['coins'];
      if (remoteCoins is int && mounted) {
        setState(() => _coins = remoteCoins);
      }
    } catch (_) {}
  }

  Future<void> _changeCoins(int delta, String reason) async {
    if (delta < 0 && _coins + delta < 0) {
      _toast('Not enough coins. Recharge first.');
      _openRechargeSheet();
    const Text('[12/31/2026 3:57 AM] Abuki:', textAlign: TextAlign.center),
    _toast('$reason (${delta > 0 ? '+$delta' : '$delta'} coins)');

    final user = widget.firebaseReady ? FirebaseAuth.instance.currentUser : null;
    if (user != null && widget.firebaseReady) {
      try {
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
          final snap = await tx.get(ref);
          final current = (snap.data()?['coins'] as int?) ?? _coins;
          final next = (current + delta) < 0 ? 0 : current + delta;
          tx.set(ref, {'coins': next}, SetOptions(merge: true));
        });
      } catch (_) {}
    }
  }

  Future<void> _pickPhoto(int slot) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (file == null) return;
      setState(() => _photos[slot] = File(file.path));
      _toast('Photo ${slot + 1} updated');
    } catch (e) {
      _toast('Could not open gallery: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  void _openRechargeSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Recharge Coins',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            for (final pack in [
              (50, '50 Birr'),
              (120, '100 Birr'),
              (300, '250 Birr'),
            ])
              ListTile(
                leading: const Icon(Icons.monetization_on, color: AppColors.primary),
                title: Text('${pack.$1} Coins'),
                subtitle: Text(pack.$2),
                trailing: ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _changeCoins(pack.$1, 'Recharged ${pack.$1}');
                  },
                  child: const Text('Add'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openChatSheet(String person) {
    final controller = TextEditingController();
    _chats.putIfAbsent(person, () => []);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final messages = _chats[person]!;
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              height: 420,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        person,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await _changeCoins(-20, 'Sent Rose to $person');
                          setModalState(() {
                            messages.add({'me': true, 'text': '🌹 Sent a Rose (20 coins)'});
                          });
                          setState(() {});
                        },
                        icon: const Icon(Icons.local_florist, size: 18),
                        label: const Text('Gift 20'),
                      ),
    final DocumentReference> userDocRef;
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView.builder(
return StreamBuilder<DocumentSnapshot>>(
                      itemBuilder: (_, i) {
                        final m = messages[i];
                        final isMe = m['me'] == true;
                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isMe ? AppColors.primary : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              m['text'] as String,
                              style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                            ),
                          ),
  Text('Coins: $coins'),
                      },
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          decoration: const InputDecoration(hintText: 'Write a message...'),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send, color: AppColors.primary),
                        onPressed: () {
                          final text = controller.text.trim();
                          if (text.isEmpty) return;
                          controller.clear();
                          setModalState(() => messages.add({'me': true, 'text': text}));
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMatchTab() {
    final p = _profiles[_profileIndex % _profiles.length];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              elevation: 4,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.accentPurple],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Chip(label: Text(p['tag']!)),
                    const SizedBox(height: 8),
                    Text(
                      p['name']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(p['city']!, style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 8),
                    Text(p['bio']!, style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              FloatingActionButton(
                heroTag: 'pass',
                backgroundColor: Colors.white,
                onPressed: () {
                  setState(() => _profileIndex++);
                  _toast('Skipped ${p['name']}');
                },
                child: const Icon(Icons.close, color: Colors.red),
              ),
              FloatingActionButton(
                heroTag: 'super',
                backgroundColor: AppColors.accentPurple,
                onPressed: () async {
                  await _changeCoins(-15, 'Super Like ${p['name']}');
                  setState(() {
                    _likedBy.insert(0, '${p['name']} (Super)');
                    _profileIndex++;
                  });
                },
                child: const Icon(Icons.star, color: Colors.white),
              ),
              FloatingActionButton(
                heroTag: 'like',
                backgroundColor: AppColors.primary,
                onPressed: () {
                  setState(() {
                    _likedBy.insert(0, p['name']!);
                    _profileIndex++;
                  });
                  _toast('Liked ${p['name']}');
                },
                child: const Icon(Icons.favorite, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLikesTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _likedBy.length,
      itemBuilder: (_, i) {
        final person = _likedBy[i];
        return Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.favorite)),
            title: Text(person),
            subtitle: const Text('Tap to chat or send a gift'),
            trailing: IconButton(
              icon: const Icon(Icons.chat_bubble, color: AppColors.primary),
              onPressed: () => _openChatSheet(person),
            ),
            onTap: () => _openChatSheet(person),
          ),
        );
      },
    );
  }

  Widget _buildChatTab() {
    final names = _chats.keys.toList();
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: names.length,
      itemBuilder: (_, i) {
        final name = names[i];
        final last = _chats[name]!.last['text'] as String;
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(name[0])),
            title: Text(name),
            subtitle: Text(last, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openChatSheet(name),
          ),
        );
      },
    );
  }

  Widget _buildLiveTab() {
    final msgCtrl = TextEditingController();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            color: AppColors.darkCard,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _isLive ? Icons.sensors : Icons.live_tv,
                    color: _isLive ? Colors.redAccent : Colors.white70,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activeRoom,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _isLive ? 'LIVE NOW • Party Room Active' : 'Offline • Tap Go Live',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _isLive = !_isLive;
                        _liveMessages.add(
                          _isLive ? '$_userName went LIVE!' : '$_userName ended the live.',
                        );
                      });
                    },
                    child: Text(_isLive ? 'End Live' : 'Go Live'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Party Room Seats', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: _partySeats.length,
            itemBuilder: (_, i) {
              final occupant = _partySeats[i];
              return InkWell(
                onTap: () {
                  setState(() {
                    _partySeats[i] = occupant == null ? _userName : null;
                    _liveMessages.add(
                      occupant == null
                          ? '$_userName took Seat ${i + 1}'
                          : 'Seat ${i + 1} is now open',
                    );
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: occupant == null ? Colors.grey.shade200 : AppColors.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.primary),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(occupant == null ? Icons.event_seat : Icons.mic),
                      Text(occupant ?? 'Seat ${i + 1}', style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: _liveMessages.length,
              itemBuilder: (_, i) => ListTile(
                dense: true,
                leading: const Icon(Icons.bolt, size: 16),
                title: Text(_liveMessages[i]),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: msgCtrl,
                  decoration: const InputDecoration(hintText: 'Say something in party...'),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send, color: AppColors.primary),
                onPressed: () {
                  final t = msgCtrl.text.trim();
                  if (t.isEmpty) return;
                  msgCtrl.clear();
                  setState(() => _liveMessages.add('$_userName: $t'));
                },
              ),
              IconButton(
                icon: const Icon(Icons.card_giftcard, color: AppColors.accentPurple),
                onPressed: () async {
                  await _changeCoins(-30, 'Sent Party Gift');
                  setState(() => _liveMessages.add('$_userName sent a VIP Gift (30 coins)!'));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMeTab() {
    final labels = ['Main', 'Photo 2', 'Photo 3', 'Photo 4', 'Photo 5', '+'];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 42,
            backgroundColor: AppColors.primary.withOpacity(0.15),
            backgroundImage: _photos[0] != null ? FileImage(_photos[0]!) : null,
            child: _photos[0] == null
                ? Text(
                    _userName[0].toUpperCase(),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          Text(_userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text(_userBio, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.monetization_on, color: AppColors.primary),
              title: Text('$_coins Coins'),
              subtitle: const Text('Tap to recharge'),
              trailing: ElevatedButton(
                onPressed: _openRechargeSheet,
                child: const Text('+ Coins'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: 6,
            itemBuilder: (_, i) {
              final img = _photos[i];
              return InkWell(
                onTap: () => _pickPhoto(i),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.black12),
                    image: img != null
                        ? DecorationImage(image: FileImage(img), fit: BoxFit.cover)
                        : null,
                  ),
                  child: img == null
                      ? Center(child: Text(labels[i], style: const TextStyle(fontWeight: FontWeight.w600)))
                      : null,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          ListTile(
            title: const Text('Gender'),
            trailing: DropdownButton<String>(
              value: _gender,
              items: const [
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Female', child: Text('Female')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _gender = v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Edit Name & Bio'),
            onTap: () {
              final nameC = TextEditingController(text: _userName);
              final bioC = TextEditingController(text: _userBio);
              showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Edit Profile'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Name')),
                      TextField(controller: bioC, decoration: const InputDecoration(labelText: 'Bio')),
                    ],
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _userName = nameC.text.trim().isEmpty ? _userName : nameC.text.trim();
                          _userBio = bioC.text.trim();
                        });
                        Navigator.pop(ctx);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout'),
            onTap: () async {
              if (widget.firebaseReady) {
                try {
                  await FirebaseAuth.instance.signOut();
                } catch (_) {}
              }
              _toast('Signed out');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildMatchTab(),
      _buildLikesTab(),
      _buildChatTab(),
      _buildLiveTab(),
      _buildMeTab(),
    ];
    final titles = ['EthioMatch', 'Likes', 'Chat', 'Live & Party', 'Me'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          TextButton.icon(
            onPressed: _openRechargeSheet,
            icon: const Icon(Icons.monetization_on, size: 18),
            label: Text('$_coins'),
          ),
        ],
      ),
      body: tabs[_tabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primary,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.local_fire_department), label: 'Match'),
          BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: 'Likes'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Chat'),
          BottomNavigationBarItem(icon: Icon(Icons.live_tv), label: 'Live'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Me'),
        ],
      ),
    );
  }
}
