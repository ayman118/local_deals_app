import 'dart:convert';
import 'dart:math';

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
                  ? 'Administrator'
                  : store.signedIn
                  ? 'My account'
                  : 'Guest',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 5),
            Text(
              store.email ?? 'Sign in to save your favorites and alerts to your own account. Guest data stays on this device.',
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
                      child: Text(register ? 'Create account' : 'Sign in'),
                    ),
                if (store.admin)
                  FilledButton.icon(
                    icon: const Icon(Icons.bug_report_outlined),
                    label: const Text('Admin tools'),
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
                    child: const Text('Sign out'),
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
      widget.register,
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
    final action = widget.register ? 'Create account' : 'Sign in';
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
                decoration: const InputDecoration(labelText: 'Email'),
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
                  labelText: 'Password',
                  helperText: '12–128 characters',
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
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy ? 'Please wait…' : action),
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
  String? demo;
  void reload() {
    setState(() {
      demo = null;
      result = widget.store.diagnostics();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Admin tools'),
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Reload diagnostics',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListenableBuilder(
      listenable: widget.store,
      builder: (context, child) {
        final store = widget.store;
        if (!store.admin) {
          return const Center(child: Text('Administrator session required.'));
        }
        return FutureBuilder<Json>(
          future: result,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return const Center(
                child: Text('Could not load diagnostics. Try refreshing.'),
              );
            }
            final data = snap.data!;
            final items = (data['items'] as List)
                .cast<Json>()
                .map(Deal.fromJson)
                .toList();
            final updated = data['updated'] == 0
                ? 'No successful import yet'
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
                        'Server diagnostics',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('MongoDB connected • ${data["users"]} accounts'),
                      Text(
                        'Jumia • ${data["count"]} offers • ${data["failed"] ? "Last refresh failed" : "Last import"}',
                      ),
                      Text(updated),
                      const Divider(height: 32),
                      Text(
                        'Test catalog · ${store.city}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Text(
                        'Samples and simulated price drops stay on this screen.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {
                          final d = items.firstWhere(
                            (v) => store.interests.contains(v.cat),
                          );
                          final off = max(store.minimum, d.discount + 10);
                          setState(
                            () => demo =
                                'Test alert • ${d.name} • $off% off • ${dh(d.old * (100 - off) / 100)}',
                          );
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(demo!)));
                        },
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('Simulate a price drop'),
                      ),
                      if (demo != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(demo!),
                        ),
                      const SizedBox(height: 12),
                    ],
                  );
                }
                final d = items[i - 1];
                return ListTile(
                  leading: Image.memory(
                    base64Decode(d.img),
                    width: 52,
                    height: 52,
                  ),
                  title: Text(d.name),
                  subtitle: Text('${d.store} · ${d.discount}% off'),
                  trailing: Text(dh(d.price)),
                );
              },
            );
          },
        );
      },
    ),
  );
}
