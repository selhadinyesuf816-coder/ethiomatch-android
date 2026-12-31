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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE91E63)),
        scaffoldBackgroundColor: const Color(0xFFF9F6F8),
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
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _FindingMatchesScreen();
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

class _FindingMatchesScreen extends StatelessWidget {
  const _FindingMatchesScreen();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFCE4EC), Color(0xFFF8BBD0)],
        ),
      ),
      child: const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: Color(0xFFE91E63),
                child: Text('♥', style: TextStyle(fontSize: 38, color: Colors.white)),
              ),
              SizedBox(height: 22),
              Text(
                'Finding Your Matches',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF212121),
                ),
              ),
              SizedBox(height: 6),
              Text('Checking preferences...', style: TextStyle(color: Colors.black54)),
              SizedBox(height: 20),
              SizedBox(
                width: 180,
                child: LinearProgressIndicator(color: Color(0xFFE91E63)),
              ),
            ],
          ),
        ),
      ),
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
      if (mounted) setState(() => _loading = false);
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
      _DiscoverProfileTab(userDocRef: userDocRef),
      const _LikesGridTab(),
      _ChatAndPartyTab(userDocRef: userDocRef, email: email),
      _MeProfileTab(userDocRef: userDocRef, email: email, uid: widget.user.uid),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFECE6EA))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavBtn(
                  glyph: '⌂',
                  label: 'Match',
                  active: _index == 0,
                  onTap: () => setState(() => _index = 0),
                ),
                _NavBtn(
                  glyph: '♡',
                  label: 'Likes',
                  active: _index == 1,
                  onTap: () => setState(() => _index = 1),
                ),
                _NavBtn(
                  glyph: '✉',
                  label: 'Chat',
                  active: _index == 2,
                  onTap: () => setState(() => _index = 2),
                ),
                _NavBtn(
                  glyph: '☺',
                  label: 'Me',
                  active: _index == 3,
                  onTap: () => setState(() => _index = 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBtn extends StatelessWidget {
  const _NavBtn({
    required this.glyph,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String glyph;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFFE91E63) : Colors.black54;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            glyph,
            style: TextStyle(fontSize: 20, color: color, fontWeight: FontWeight.bold),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverProfileTab extends StatefulWidget {
  const _DiscoverProfileTab({required this.userDocRef});
  final DocumentReference userDocRef;

  @override
  State<_DiscoverProfileTab> createState() => _DiscoverProfileTabState();
}

class _DiscoverProfileTabState extends State<_DiscoverProfileTab> {
  int _idx = 0;

  final List> _profiles = [
    {
      'name': 'Semu, 23',
      'tagline': 'beautiful future together',
      'location': 'Addis Ababa, Ethiopia · 248 km away',
      'religion': 'Orthodox',
      'goal': 'Long-term partner',
      'profession': 'Sales',
      'education': 'Some college',
      'languages': ['Amharic', 'Tigrigna', 'English'],
      'interests': ['Yoga', 'Cultural Experiences', 'Movies', 'Hiking', 'Beach'],
    },
    {
      'name': 'Hana, 25',
      'tagline': 'coffee, music & honest talks',
      'location': 'Bahir Dar, Ethiopia · 110 km away',
      'religion': 'Orthodox',
      'goal': 'Serious relationship',
      'profession': 'Designer',
      'education': 'Bachelor degree',
      'languages': ['Amharic', 'English'],
      'interests': ['Music', 'Travel', 'Books', 'Cafes'],
    },
  ];

  void _next(String action) {
    final name = (_profiles[_idx]['name'] as String?) ?? '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$action $name'),
        duration: const Duration(milliseconds: 700),
      ),
    );
    setState(() => _idx = (_idx + 1) % _profiles.length);
  }

  @override
  Widget build(BuildContext context) {
    final p = _profiles[_idx];
    final langs = (p['languages'] as List<dynamic>?) ?? const [];
    final interests = (p['interests'] as List<dynamic>?) ?? const [];
    final tagline = (p['tagline'] as String?) ?? '';
    final name = (p['name'] as String?) ?? '';

    return SafeArea(
      child: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 100),
            children: [
              Text(tagline, style: const TextStyle(color: Colors.black54, fontSize: 15)),
              Row(
                children: [
                  Text(name, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 8),
                  const CircleAvatar(
                    radius: 11,
                    backgroundColor: Color(0xFF1E88E5),
                    child: Text(
                      'v',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _InfoCard(title: 'LOCATION', value: (p['location'] as String?) ?? '', badge: 'LOC'),
              _InfoCard(title: 'RELIGION', value: (p['religion'] as String?) ?? '', badge: 'REL'),
              _InfoCard(title: 'RELATIONSHIP GOAL', value: (p['goal'] as String?) ?? '', badge: 'GOAL'),
              _InfoCard(title: 'PROFESSION', value: (p['profession'] as String?) ?? '', badge: 'JOB'),
              _InfoCard(title: 'EDUCATION', value: (p['education'] as String?) ?? '', badge: 'EDU'),
              _ChipCard(title: 'LANGUAGE', items: langs),
              _ChipCard(title: 'INTERESTS', items: interests),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ActionCircle(
                  label: 'X',
                  color: Colors.white,
                  textColor: const Color(0xFFE91E63),
                  onTap: () => _next('Passed'),
                ),
                const SizedBox(width: 18),
                _ActionCircle(
                  label: 'MSG',
                  color: const Color(0xFF424242),
                  textColor: Colors.white,
                  onTap: () => _next('Messaged'),
                ),
                const SizedBox(width: 18),
                _ActionCircle(
                  label: 'LIKE',
                  color: const Color(0xFFE91E63),
                  textColor: Colors.white,
                  onTap: () => _next('Liked'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.value, required this.badge});
  final String title;
  final String value;
  final String badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                badge,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE91E63)),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChipCard extends StatelessWidget {
  const _ChipCard({required this.title, required this.items});
  final String title;
  final List<dynamic> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                Chip(label: Text('$item'), backgroundColor: const Color(0xFFF7F4F7)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(32),
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
        ),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 13, color: textColor, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _LikesGridTab extends StatefulWidget {
  const _LikesGridTab();

  @override
  State<_LikesGridTab> createState() => _LikesGridTabState();
}

class _LikesGridTabState extends State<_LikesGridTab> {
  int _seg = 1;

  @override
  Widget build(BuildContext context) {
    final labels = ['Received', 'Sent', 'Passed'];
    final people = [
      {'name': 'Heru, 25', 'dist': 'Ethiopia · 287 km', 'color': const Color(0xFFD7CCC8)},
      {'name': 'Rich, 29', 'dist': 'Ethiopia · 60 km', 'color': const Color(0xFFF8BBD0)},
      {'name': 'Mahi, 24', 'dist': 'Ethiopia · 190 km', 'color': const Color(0xFFE1BEE7)},
      {'name': 'Sara, 26', 'dist': 'Ethiopia · 85 km', 'color': const Color(0xFFBBDEFB)},
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFEDE7EC), borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                for (int i = 0; i < labels.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _seg = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _seg == i ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          labels[i],
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _seg == i ? const Color(0xFFE91E63) : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "People you're interested in",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Text(
            'You made the first move. See who catches your eye next.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: people.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (_, i) {
              final person = people[i];
              final pName = (person['name'] as String?) ?? '';
              final pDist = (person['dist'] as String?) ?? '';
              return Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: person['color'] as Color,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          pName.isNotEmpty ? pName[0] : '?',
                          style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(pDist, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ChatAndPartyTab extends StatelessWidget {
  const _ChatAndPartyTab({required this.userDocRef, required this.email});
  final DocumentReference userDocRef;
  final String email;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Center(
            child: Text('Chat & Party', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Text('♥')),
              title: const Text('Online Match'),
              subtitle: const Text('Quick match in Ethiopia'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const _FindingMatchesScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Text('GAME')),
              title: const Text('Coin Game (Heads / Tails)'),
              subtitle: const Text('Wager 10 coins in Firestore'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _CoinGameScreen(userDocRef: userDocRef),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Text('OK')),
              title: const Text('EthioMatch Official'),
              subtitle: Text('Signed in as $email'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeProfileTab extends StatelessWidget {
  const _MeProfileTab({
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
      child: StreamBuilder<DocumentSnapshot<Object?>>(
        stream: userDocRef.snapshots(),
        builder: (context, snap) {
          final raw = snap.data?.data();
          final map = raw is Map ? raw : const <Object?, Object?>{};
          final coins = (map['coins'] as num?)?.toInt() ?? 0;

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Chip(label: Text('◆ $coins Coins')),
                  const Spacer(),
                  TextButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Logout'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE91E63), width: 3),
                      ),
                      child: CircleAvatar(
                        radius: 46,
                        child: Text(
                          email.isNotEmpty ? email[0].toUpperCase() : 'U',
                          style: const TextStyle(fontSize: 32),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      email.split('@').first,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    Text(email, style: const TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Photos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFCE4EC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text('Main'),
                        ),
                        for (int i = 0; i < 4; i++)
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3E5F5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text('Photo ${i + 2}'),
                          ),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F5F5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text('+', style: TextStyle(fontSize: 28, color: Color(0xFFE91E63))),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  title: const Text('Recharge Coins (Test)'),
                  subtitle: const Text('Add +50 coins to Firestore'),
                  trailing: FilledButton(
                    onPressed: () => userDocRef.set({'coins': coins + 50}, SetOptions(merge: true)),
                    child: const Text('+50'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const _ProfileRow(label: 'Gender', value: 'Male'),
              const _ProfileRow(label: 'Age', value: '27 years'),
              const _ProfileRow(label: 'Religion', value: 'Unspecified'),
              const _ProfileRow(label: 'Relationship goal', value: 'Unspecified'),
              const _ProfileRow(label: 'Height', value: '1.71 m'),
              const _ProfileRow(label: 'Education', value: 'Unspecified'),
              const _ProfileRow(label: 'Job', value: 'Unspecified'),
              const SizedBox(height: 8),
              Text('UID: $uid', style: const TextStyle(fontSize: 12, color: Colors.black45)),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.black87)),
          const Spacer(),
          Text(value, style: const TextStyle(color: Colors.black54)),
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
        final data = raw is Map ? raw : const <Object?, Object?>{};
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
                FilledButton(onPressed: _busy ? null : () => _flip(true), child: const Text('Heads')),
                const SizedBox(width: 16),
                FilledButton.tonal(onPressed: _busy ? null : () => _flip(false), child: const Text('Tails')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
