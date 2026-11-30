import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.user, required this.role});

  final User user;
  final String role;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  late final Stream<DatabaseEvent> _sensorStream = FirebaseDatabase.instance
      .ref('sensors')
      .onValue;
  late final Stream<DatabaseEvent> _irrigationStream = FirebaseDatabase.instance
      .ref('ai/irrigation')
      .onValue;
  late final Stream<DatabaseEvent> _predictionStream = FirebaseDatabase.instance
      .ref('ai/prediction')
      .onValue;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _historyStream =
      FirebaseFirestore.instance
          .collection('irrigation_events')
          .orderBy('opened_at', descending: true)
          .limit(30)
          .snapshots();

  Future<void> _signOut() => FirebaseAuth.instance.signOut();

  @override
  Widget build(BuildContext context) {
    final pages = [
      OverviewPage(
        sensorStream: _sensorStream,
        irrigationStream: _irrigationStream,
        predictionStream: _predictionStream,
      ),
      HistoryPage(historyStream: _historyStream),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            const Icon(Icons.eco_rounded, color: accentGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _selectedIndex == 0 ? 'Ma parcelle' : 'Historique',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Compte',
            onSelected: (value) {
              if (value == 'logout') _signOut();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.user.email ?? 'Compte Firebase'),
                    Text(
                      widget.role == 'operator' ? 'Opérateur' : 'Lecteur',
                      style: const TextStyle(color: mutedText, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout),
                  title: Text('Se déconnecter'),
                ),
              ),
            ],
            icon: const Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Vue d’ensemble',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Historique'),
        ],
      ),
    );
  }
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({
    super.key,
    required this.sensorStream,
    required this.irrigationStream,
    required this.predictionStream,
  });

  final Stream<DatabaseEvent> sensorStream;
  final Stream<DatabaseEvent> irrigationStream;
  final Stream<DatabaseEvent> predictionStream;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const Text('État de la parcelle', style: TextStyle(color: mutedText)),
        const SizedBox(height: 12),
        StreamBuilder<DatabaseEvent>(
          stream: sensorStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return DataErrorCard(message: _firebaseReadError(snapshot.error));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingCard(label: 'Connexion aux capteurs…');
            }
            final value = snapshot.data?.snapshot.value;
            if (value is! Map) {
              return const InfoCard(
                icon: Icons.sensors_off_outlined,
                title: 'Aucune mesure reçue',
                message:
                    'Démarrez la simulation ESP32 pour envoyer des mesures.',
              );
            }
            return MetricGrid(values: value);
          },
        ),
        const SizedBox(height: 16),
        StreamBuilder<DatabaseEvent>(
          stream: irrigationStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return DataErrorCard(message: _firebaseReadError(snapshot.error));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingCard(
                label: 'Chargement de la recommandation…',
              );
            }
            final value = snapshot.data?.snapshot.value;
            if (value is! Map) {
              return const InfoCard(
                icon: Icons.water_drop_outlined,
                title: 'Irrigation en attente',
                message: 'La recommandation apparaîtra lorsque le serveur IA aura démarré.',
              );
            }
            return IrrigationCard(values: value);
          },
        ),
        const SizedBox(height: 16),
        StreamBuilder<DatabaseEvent>(
          stream: predictionStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return DataErrorCard(message: _firebaseReadError(snapshot.error));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingCard(label: 'Chargement de la prédiction…');
            }
            final value = snapshot.data?.snapshot.value;
            if (value is! Map) return const SizedBox.shrink();
            final temperature = _number(value['temperature']);
            final humidity = _number(value['humidity']);
            if (temperature == null && humidity == null) {
              return const SizedBox.shrink();
            }
            return InfoCard(
              icon: Icons.auto_awesome_outlined,
              title: 'Prochaine mesure estimée',
              message: [
                if (temperature != null)
                  'Température : ${temperature.toStringAsFixed(1)} °C',
                if (humidity != null)
                  'Humidité de l’air : ${humidity.toStringAsFixed(1)} %',
              ].join('   ·   '),
            );
          },
        ),
      ],
    );
  }
}

class MetricGrid extends StatelessWidget {
  const MetricGrid({super.key, required this.values});

  final Map values;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      _Metric(
        'Température',
        _number(values['temperature']),
        '°C',
        Icons.thermostat,
      ),
      _Metric('Humidité air', _number(values['humidity']), '%', Icons.water),
      _Metric(
        'Humidité sol',
        _number(values['soil_moisture']),
        '%',
        Icons.grass,
      ),
      _Metric('pH du sol', _number(values['ph']), 'pH', Icons.science_outlined),
      _Metric(
        'Luminosité',
        _number(values['light']),
        '%',
        Icons.wb_sunny_outlined,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: metrics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 118,
          ),
          itemBuilder: (context, index) => _MetricCard(metric: metrics[index]),
        );
      },
    );
  }
}

class _Metric {
  const _Metric(this.label, this.value, this.unit, this.icon);

  final String label;
  final double? value;
  final String unit;
  final IconData icon;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(metric.icon, size: 18, color: accentGreen),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: mutedText, fontSize: 12),
                  ),
                ),
              ],
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: metric.value?.toStringAsFixed(1) ?? '—',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  TextSpan(
                    text: ' ${metric.unit}',
                    style: const TextStyle(fontSize: 12, color: mutedText),
                  ),
                ],
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class IrrigationCard extends StatelessWidget {
  const IrrigationCard({super.key, required this.values});

  final Map values;

  @override
  Widget build(BuildContext context) {
    final need = values['need']?.toString();
    final action = values['action']?.toString() ?? 'En attente';
    final reason = values['reason']?.toString();
    final needLabel = switch (need) {
      'Low' => 'Faible',
      'Medium' => 'Moyen',
      'High' => 'Élevé',
      _ => 'Pas de décision',
    };
    final color = switch (need) {
      'High' => const Color(0xFFFF8A65),
      'Medium' => const Color(0xFFFFD166),
      'Low' => accentGreen,
      _ => mutedText,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.water_drop_outlined, color: accentGreen),
                SizedBox(width: 8),
                Text(
                  'Conseil d’irrigation',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    needLabel,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                Text(
                  values['mode'] == 'auto' ? 'Automatique' : 'Manuel',
                  style: const TextStyle(color: mutedText),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _actionLabel(action),
              style: const TextStyle(color: Colors.white),
            ),
            if (reason != null && reason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                reason,
                style: const TextStyle(color: mutedText, fontSize: 12),
              ),
            ],
            if (values['error'] is String &&
                (values['error'] as String).isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                values['error'] as String,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.historyStream});

  final Stream<QuerySnapshot<Map<String, dynamic>>> historyStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: historyStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: DataErrorCard(message: _firebaseReadError(snapshot.error)),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: LoadingCard(label: 'Chargement de l’historique…'),
          );
        }
        final events = snapshot.data?.docs ?? [];
        if (events.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: InfoCard(
                icon: Icons.history,
                title: 'Pas encore d’événement',
                message:
                    'Les ouvertures de la vanne terminées apparaîtront ici.',
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: events.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final event = events[index].data();
            final openedAt = _dateTime(event['opened_at']);
            final duration = _number(event['duration_s']);
            final need = event['need']?.toString();
            final reason = event['reason']?.toString();
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF1F3B32),
                  child: Icon(Icons.water_drop, color: accentGreen),
                ),
                title: Text(
                  openedAt == null
                      ? 'Ouverture de vanne'
                      : _formatDate(openedAt),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    [
                      if (duration != null)
                        'Durée : ${_formatDuration(duration)}',
                      if (need != null) 'Besoin : ${_needLabel(need)}',
                      if (reason != null && reason.isNotEmpty) reason,
                    ].join('\n'),
                  ),
                ),
                isThreeLine: reason != null && reason.isNotEmpty,
              ),
            );
          },
        );
      },
    );
  }
}

class DataErrorCard extends StatelessWidget {
  const DataErrorCard({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.warning_amber_rounded,
      title: 'Données indisponibles',
      message: message,
      iconColor: Theme.of(context).colorScheme.error,
    );
  }
}

class LoadingCard extends StatelessWidget {
  const LoadingCard({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accentGreen,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label, style: const TextStyle(color: mutedText)),
            ),
          ],
        ),
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor = accentGreen,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Text(message, style: const TextStyle(color: mutedText)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

double? _number(Object? value) => value is num ? value.toDouble() : null;

String _firebaseReadError(Object? error) {
  if (error is FirebaseException && error.code == 'permission-denied') {
    return 'Accès refusé par Firebase. Vérifiez le rôle du compte et les règles '
        'publiées. Les règles cibles du dépôt ne sont pas encore déployées.';
  }
  return error?.toString() ?? 'Une erreur inconnue est survenue.';
}

String _actionLabel(String action) => switch (action) {
  'open' => 'Ouverture commandée',
  'close' => 'Fermeture commandée',
  'keep_open' => 'Vanne maintenue ouverte',
  'keep_closed' => 'Vanne maintenue fermée',
  'manual' => 'Mode manuel',
  _ => action,
};

String _needLabel(String need) => switch (need) {
  'Low' => 'faible',
  'Medium' => 'moyen',
  'High' => 'élevé',
  _ => need,
};

DateTime? _dateTime(Object? value) {
  if (value is Timestamp) return value.toDate().toLocal();
  if (value is DateTime) return value.toLocal();
  if (value is String) return DateTime.tryParse(value)?.toLocal();
  return null;
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} à $hour:$minute';
}

String _formatDuration(double seconds) {
  final total = seconds.round();
  if (total < 60) return '$total s';
  final minutes = total ~/ 60;
  final remainingSeconds = total % 60;
  if (minutes < 60) return '$minutes min $remainingSeconds s';
  final hours = minutes ~/ 60;
  return '$hours h ${minutes % 60} min';
}
