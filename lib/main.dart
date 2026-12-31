import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const EthioMatchApp());
}

class EthioMatchApp extends StatelessWidget {
  const EthioMatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EthioMatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7C4DFF)),
        scaffoldBackgroundColor: const Color(0xFFF8F7FC),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) {
          return const AuthScreen();
        }
        return MainShell(user: user);
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLogin = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();
      UserCredential cred;
      if (_isLogin) {
        cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final uid = cred.user?.uid;
        if (uid != null) {
          await FirebaseFirestore.instance.collection('users').doc(uid).set(
            {
              'email': email,
              'name': email.split('@').first,
              'coins': 100,
              'createdAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Authentication error');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isLogin ? 'EthioMatch Login' : 'Sign Up')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'EthioMatch',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                child: Text(
                  _loading ? 'Please wait...' : (_isLogin ? 'Login' : 'Create Account'),
                ),
              ),
            ),
            TextButton(
              onPressed: _loading
                  ? null
                  : () => setState(() {
                        _isLogin = !_isLogin;
                        _error = null;
                      }),
              child: Text(
                _isLogin ? 'Need an account? Sign up' : 'Already have an account? Login',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.user});
  final User user;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final userDocRef =
        FirebaseFirestore.instance.collection('users').doc(widget.user.uid);
    final email = widget.user.email ?? 'No email';

    final pages = [
      _MatchFeedTab(userDocRef: userDocRef),
      _PartyRoomsTab(userDocRef: userDocRef),
      _MomentsTab(userDocRef: userDocRef),
      _ChatInboxTab(email: email),
      _ProfileTab(userDocRef: userDocRef, email: email, uid: widget.user.uid),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Match'),
          NavigationDestination(icon: Icon(Icons.mic_rounded), label: 'Party'),
          NavigationDestination(icon: Icon(Icons.public_rounded), label: 'Moments'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Me'),
        ],
      ),
    );
  }
}

class _MatchFeedTab extends StatefulWidget {
  const _MatchFeedTab({required this.userDocRef});
  final DocumentReference userDocRef;

  @override
  State<_MatchFeedTab> createState() => _MatchFeedTabState();
}

class _MatchFeedTabState extends State<_MatchFeedTab> {
  bool _domestic = true;

  void _openGiftSheet(String targetName) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF181822),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _GiftSheet(
        targetName: targetName,
        userDocRef: widget.userDocRef,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final users = [
      {'name': 'Hana', 'age': '25', 'bio': 'Looking for genuine chat in Ethiopia'},
      {'name': 'Samri', 'age': '24', 'bio': 'Music, coffee & voice rooms'},
      {'name': 'Selam', 'age': '27', 'bio': 'Friendly match & party games'},
      {'name': 'Noah', 'age': '29', 'bio': 'Travel & tech talks'},
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              const Text(
                'EthioMatch',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              StreamBuilder(
                stream: widget.userDocRef.snapshots(),
                builder: (context, snap) {
                  final raw = snap.data?.data();
                  final map = raw is Map ? raw : const {};
                  final coins = (map['coins'] as num?)?.toInt() ?? 0;
                  return Chip(
                    avatar: const Icon(Icons.diamond_rounded, size: 18),
                    label: Text('$coins'),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Row(
            children: [
              Expanded(child: _QuickMatchCard(title: 'Soul Game', sub: 'Online', color: Color(0xFFFFE5EE), icon: Icons.favorite_rounded)),
              SizedBox(width: 8),
              Expanded(child: _QuickMatchCard(title: 'Voice Game', sub: '10 left', color: Color(0xFFE3F7EC), icon: Icons.call_rounded)),
              SizedBox(width: 8),
              Expanded(child: _QuickMatchCard(title: 'Party Match', sub: 'Live', color: Color(0xFFF1E7FF), icon: Icons.mic_rounded)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.travel_explore_rounded, color: Color(0xFF7C4DFF)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _domestic ? 'Domestic Match (Ethiopia)' : 'Worldwide Match',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                ChoiceChip(
                  label: const Text('Domestic'),
                  selected: _domestic,
                  onSelected: (_) => setState(() => _domestic = true),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Global'),
                  selected: !_domestic,
                  onSelected: (_) => setState(() => _domestic = false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final u in users)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFEDE7F6),
                  child: Text(u['name']![0]),
                ),
                title: Text('${u['name']} · ${u['age']}'),
                subtitle: Text(u['bio']!),
                trailing: FilledButton.tonal(
                  onPressed: () => _openGiftSheet(u['name']!),
                  child: const Text('Gift'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickMatchCard extends StatelessWidget {
  const _QuickMatchCard({
    required this.title,
    required this.sub,
    required this.color,
    required this.icon,
  });
  final String title;
  final String sub;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Icon(icon, size: 26),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          Text(sub, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _PartyRoomsTab extends StatelessWidget {
  const _PartyRoomsTab({required this.userDocRef});
  final DocumentReference userDocRef;

  @override
  Widget build(BuildContext context) {
    final rooms = [
      {'title': 'Addis Night Lounge', 'count': '5'},
      {'title': 'Amharic Music & Chill', 'count': '8'},
      {'title': 'Coin Flip Arena', 'count': '3'},
    ];

    return Container(
      color: const Color(0xFF14131B),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const Text(
              'Party Chat',
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _DarkActionTile(
                    label: 'Ranking',
                    icon: Icons.emoji_events_rounded,
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DarkActionTile(
                    label: 'Coin Game',
                    icon: Icons.casino_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _CoinGameScreen(userDocRef: userDocRef),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final r in rooms)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF23212F),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(child: Icon(Icons.graphic_eq_rounded)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        r['title']!,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text('${r['count']} online', style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DarkActionTile extends StatelessWidget {
  const _DarkActionTile({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF23212F),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.amber),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _MomentsTab extends StatelessWidget {
  const _MomentsTab({required this.userDocRef});
  final DocumentReference userDocRef;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('Moments', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(child: Text('F')),
                    title: Text('fifi24'),
                    subtitle: Text('Active 4h ago'),
                  ),
                  Text('Thanks for joining EthioMatch community!'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatInboxTab extends StatelessWidget {
  const _ChatInboxTab({required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Center(
            child: Text('Chat', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 16),
          const Card(
            child: ListTile(
              leading: CircleAvatar(child: Icon(Icons.favorite_rounded)),
              title: Text('Online Match'),
              subtitle: Text('Find new friends in Ethiopia'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.verified_rounded)),
              title: const Text('EthioMatch Official'),
              subtitle: Text('Signed in as $email'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.userDocRef,
    required this.email,
    required this.uid,
  });
  final DocumentReference userDocRef;
  final String email;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: StreamBuilder(
        stream: userDocRef.snapshots(),
        builder: (context, snap) {
          final raw = snap.data?.data();
          final map = raw is Map ? raw : const {};
          final coins = (map['coins'] as num?)?.toInt() ?? 0;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const CircleAvatar(radius: 30, child: Icon(Icons.person_rounded, size: 32)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(email, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        Text('Coins: $coins', style: const TextStyle(color: Color(0xFF7C4DFF))),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded),
                    onPressed: () => FirebaseAuth.instance.signOut(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.diamond_rounded, color: Colors.cyan),
                  title: const Text('Recharge Coins (Manual / Test)'),
                  subtitle: const Text('Add +50 test coins to Firestore'),
                  trailing: FilledButton(
                    onPressed: () => userDocRef.set(
                      {'coins': coins + 50},
                      SetOptions(merge: true),
                    ),
                    child: const Text('+50'),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.casino_rounded, color: Color(0xFF7C4DFF)),
                  title: const Text('Heads or Tails Game'),
                  subtitle: const Text('Wager 10 coins'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => _CoinGameScreen(userDocRef: userDocRef)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('UID: $uid', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          );
        },
      ),
    );
  }
}

class _GiftSheet extends StatelessWidget {
  const _GiftSheet({required this.targetName, required this.userDocRef});
  final String targetName;
  final DocumentReference userDocRef;

  Future<void> _sendGift(BuildContext context, int cost, String giftName) async {
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(userDocRef);
        final raw = snap.data();
        final data = raw is Map ? raw : const {};
        final current = (data['coins'] as num?)?.toInt() ?? 0;
        if (current < cost) {
          throw Exception('Not enough coins');
        }
        tx.set(userDocRef, {'coins': current - cost}, SetOptions(merge: true));
      });
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sent $giftName to $targetName!')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gifts = [
      {'name': 'Rose', 'cost': 1},
      {'name': 'Heart', 'cost': 5},
      {'name': 'Crown', 'cost': 20},
    ];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Send gift to $targetName', style: const TextStyle(color: Colors.white, fontSize: 18)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final g in gifts)
                ElevatedButton(
                  onPressed: () => _sendGift(context, g['cost'] as int, g['name'] as String),
                  child: Text('${g['name']} (${g['cost']})'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoinGameScreen extends StatefulWidget {
  const _CoinGameScreen({required this.userDocRef});
  final DocumentReference userDocRef;

  @override
  State<_CoinGameScreen> createState() => _CoinGameScreenState();
}

class _CoinGameScreenState extends State<_CoinGameScreen> {
  final Random _rng = Random();
  String _status = 'Pick Heads or Tails (10 coins)';
  bool _busy = false;

  Future<void> _flip(bool pickHeads) async {
    setState(() => _busy = true);
    try {
      final won = _rng.nextBool() == pickHeads;
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(widget.userDocRef);
        final raw = snap.data();
        final data = raw is Map ? raw : const {};
        final current = (data['coins'] as num?)?.toInt() ?? 0;
        final next = won ? current + 10 : max(0, current - 10);
        tx.set(widget.userDocRef, {'coins': next}, SetOptions(merge: true));
      });
      setState(() => _status = won ? 'Won +10 coins!' : 'Missed! -10 coins');
    } catch (e) {
      setState(() => _status = 'Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Coin Game')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_status, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton(
                  onPressed: _busy ? null : () => _flip(true),
                  child: const Text('Heads'),
                ),
                const SizedBox(width: 16),
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _flip(false),
                  child: const Text('Tails'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
