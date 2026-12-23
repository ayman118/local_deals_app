import 'product_card.dart';

import 'package:material_ui/material_ui.dart';

import 'deal.dart';
import 'deal_store.dart';

class AccountPanel extends StatelessWidget {
  final DealStore store;
  const AccountPanel(this.store, {super.key});
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 22),
      color: const Color(0xffe3f8ee),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              store.admin
                  ? 'Administrateur'
                  : store.signedIn
                  ? 'Mon compte'
                  : 'Invité',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 5),
            Text(
              store.email ?? 'Connectez-vous pour synchroniser vos favoris et alertes. Les données invité restent sur cet appareil.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                if (!store.signedIn)
                  for (final register in [false, true])
                    FilledButton.tonal(
                      onPressed: () => showDialog<void>(
                        context: context,
                        barrierDismissible: false,
                        builder: (_) => Credentials(store, register),
                      ),
                      child: Text(register ? 'Créer un compte' : 'Connexion'),
                    ),
                if (store.admin)
                  FilledButton.icon(
                    icon: const Icon(Icons.dashboard_outlined),
                    label: const Text('Administration'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => AdminTools(store),
                      ),
                    ),
                  ),
                if (store.signedIn)
                  OutlinedButton(
                    onPressed: store.logout,
                    child: const Text('Déconnexion'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class Credentials extends StatefulWidget {
  final DealStore store;
  final bool register;
  const Credentials(this.store, this.register, {super.key});
  @override
  State<Credentials> createState() => _CredentialsState();
}

class _CredentialsState extends State<Credentials> {
  final address = TextEditingController(), password = TextEditingController();
  late bool register = widget.register;
  bool busy = false, hidden = true;
  String? error;
  @override
  void dispose() {
    address.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final problem = await widget.store.authenticate(
      register,
      address.text,
      password.text,
    );
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      busy = false;
      error = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final action = register ? 'Créer un compte' : 'Connexion';
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(action),
        scrollable: true,
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: address,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'E-mail'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: password,
                enabled: !busy,
                obscureText: hidden,
                enableSuggestions: false,
                autocorrect: false,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  helperText: '12–128 caractères',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => hidden = !hidden),
                    icon: Icon(
                      hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        register = !register;
                        error = null;
                        password.clear();
                        hidden = true;
                      }),
                child: Text(
                  register
                      ? 'Déjà inscrit ? Se connecter'
                      : 'Pas de compte ? Créer un compte',
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy ? 'Patientez…' : action),
          ),
        ],
      ),
    );
  }
}

class AdminTools extends StatefulWidget {
  final DealStore store;
  const AdminTools(this.store, {super.key});
  @override
  State<AdminTools> createState() => _AdminToolsState();
}

class _AdminToolsState extends State<AdminTools> {
  late Future<Json> result = widget.store.diagnostics();

  void reload() {
    setState(() {
      result = widget.store.diagnostics();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Administration'),
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListenableBuilder(
      listenable: widget.store,
      builder: (context, child) {
        final store = widget.store;
        if (!store.admin) {
          return const Center(child: Text('Session administrateur requise.'));
        }
        return FutureBuilder<Json>(
          future: result,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return const Center(
                child: Text('Chargement impossible. Réessayez.'),
              );
            }
            final data = snap.data!;
            final items = (data['items'] as List)
                .cast<Json>()
                .map(Deal.fromJson)
                .toList();
            final updated = data['updated'] == 0
                ? 'Aucun import réussi'
                : DateTime.fromMillisecondsSinceEpoch(data['updated'])
                      .toLocal()
                      .toString()
                      .split('.')
                      .first;
            return ListView.builder(
              padding: const EdgeInsets.all(18),
              itemCount: items.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tableau de bord',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('SQLite • ${data["users"]} comptes'),
                      Text('Dernier import : $updated'),
                      const Divider(height: 24),
                      Text(
                        'Offres en ligne et à ${store.city}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Text(
                        'Les offres masquées restent visibles ici uniquement.',
                      ),
                      if (items.isEmpty) const Text('Aucune remise importée.'),
                    ],
                  );
                }
                final d = items[i - 1];
                return ListTile(
                  leading: SizedBox(width: 52, height: 52, child: photo(d)),
                  title: Text(d.name),
                  subtitle: Text('${d.store} · ${d.discount}% de remise'),
                  trailing: Switch(
                    value: !(data['hidden'] as List).contains(d.id),
                    onChanged: (v) async {
                      try {
                        await store.visibility(d, v);
                        if (mounted) reload();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Modification impossible.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                );
              },
            );
          },
        );
      },
    ),
  );
}
