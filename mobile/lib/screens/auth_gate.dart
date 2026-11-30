import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import 'dashboard_page.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AccessMessage(
            title: 'Connexion impossible',
            message: snapshot.error.toString(),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }
        final user = snapshot.data;
        return user == null ? const LoginPage() : RoleGate(user: user);
      },
    );
  }
}

class RoleGate extends StatefulWidget {
  const RoleGate({super.key, required this.user});

  final User user;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Future<String?> _roleFuture;

  @override
  void initState() {
    super.initState();
    _roleFuture = _loadRole();
  }

  Future<String?> _loadRole() async {
    final token = await widget.user.getIdTokenResult(true);
    final role = token.claims?['role'];
    return role is String ? role : null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _roleFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AccessMessage(
            title: 'Vérification du compte impossible',
            message: snapshot.error.toString(),
            onSignOut: FirebaseAuth.instance.signOut,
          );
        }
        if (!snapshot.hasData) return const LoadingScreen();
        final role = snapshot.data;
        if (role != 'operator' && role != 'viewer') {
          return AccessMessage(
            title: 'Accès non autorisé',
            message:
                'Ce compte n’a pas le rôle « viewer » ou « operator ». '
                'Demandez à un administrateur de configurer son accès.',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        }
        return DashboardPage(user: widget.user, role: role!);
      },
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: accentGreen)),
    );
  }
}

class AccessMessage extends StatelessWidget {
  const AccessMessage({
    super.key,
    required this.title,
    required this.message,
    this.onSignOut,
  });

  final String title;
  final String message;
  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, color: accentGreen, size: 44),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: mutedText),
                ),
                if (onSignOut != null) ...[
                  const SizedBox(height: 20),
                  FilledButton.tonal(
                    onPressed: onSignOut,
                    child: const Text('Se déconnecter'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
