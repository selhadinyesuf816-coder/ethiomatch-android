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
    return StreamBuilder(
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
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF212121)),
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
            const Text('EthioMatch', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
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
                child: Text(_loading ? 'Please wait...' : (_isLogin ? 'Login' : 'Create Account')),
              ),
            ),
            TextButton(
              onPressed: _loading
                  ? null
                  : () => setState(() {
                        _isLogin = !_isLogin;
                        _error = null;
                      }),
              child: Text(_isLogin ? 'Need an account? Sign up' : 'Already have an account? Login'),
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
                _NavBtn(glyph: '⌂', label: 'Match', active: _index == 0, onTap: () => setState(() => _index = 0)),
                _NavBtn(glyph: '♡', label: 'Likes', active: _index == 1, onTap: () => setState(() => _index = 1)),
                _NavBtn(glyph: '✉', label: 'Chat', active: _index == 2, onTap: () => setState(() => _index = 2)),
                _NavBtn(glyph: '☺', label: 'Me', active: _index == 3, onTap: () => setState(() => _index = 3)),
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
          Text(glyph, style: TextStyle(fontSize: 20, color: color, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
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

  class _DiscoverProfileTabState extends State<_DiscoverProfileTab> {
  int _idx = 0;

  final _profiles = [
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
    final langs = (p['languages'] as List?) ?? const [];
    final interests = (p['interests'] as List?) ?? const [];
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
                    child: Text('v', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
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
                _ActionCircle(label: 'X', color: Colors.white, textColor: const Color(0xFFE91E63), onTap: () => _next('Passed')),
                const SizedBox(width: 18),
                _ActionCircle(label: 'MSG', color: const Color(0xFF424242), textColor: Colors.white, onTap: () => _next('Messaged')),
                const SizedBox(width: 18),
                _ActionCircle(label: 'LIKE', color: const Color(0xFFE91E63), textColor: Colors.white, onTap: () => _next('Liked')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
