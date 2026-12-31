import 'package:shared_preferences/shared_preferences.dart';
import 'package:state_shell/material.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/theme/theme.dart';

/// Where the user enters the broker's address and their own login.
class ConnectPage extends StatefulWidget {
  const ConnectPage({
    super.key,
    required this.broker,
    required this.saved,
    required this.onConnected,
    required this.onSkip,
    this.onBuiltIn,
  });

  /// Goes back to the project's own login, when the app has one.
  final VoidCallback? onBuiltIn;

  final BrokerConnection broker;
  final SharedPreferences saved;
  final VoidCallback onConnected;
  final VoidCallback onSkip;

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  late final _address = _field('address');
  late final _username = _field('username');
  late final _password = _field('password');

  TextEditingController _field(String key) =>
      TextEditingController(text: widget.saved.getString(key));

  @override
  void dispose() {
    _address.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final connected = await widget.broker.connect(
      _address.text,
      _username.text,
      _password.text,
    );
    if (!connected) return;
    // shortcut: the password is stored unencrypted, use flutter_secure_storage
    // before shipping the app to other people.
    await widget.saved.setString('address', _address.text);
    await widget.saved.setString('username', _username.text);
    await widget.saved.setString('password', _password.text);
    if (mounted) widget.onConnected();
  }

  @override
  Widget build(BuildContext context) {
    final connecting = widget.broker.status == BrokerStatus.connecting;
    final error = widget.broker.error;
    return Scaffold(
      backgroundColor: GradientHomeTheme.getBg(context),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Text(
                    'Connect to your broker',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: GradientHomeTheme.getTextPrimary(context),
                    ),
                  ),
                  TextField(
                    controller: _address,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Server',
                      hintText: 'ws://192.168.1.10:8083',
                    ),
                  ),
                  TextField(
                    controller: _username,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Username'),
                  ),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                    onSubmitted: (_) => _connect(),
                  ),
                  if (error != null)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  FilledButton(
                    // The theme's dark text on this blue is hard to read.
                    style: FilledButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    onPressed: connecting ? null : _connect,
                    child: Text(connecting ? 'Connecting…' : 'Connect'),
                  ),
                  if (widget.onBuiltIn != null)
                    OutlinedButton(
                      onPressed: widget.onBuiltIn,
                      child: const Text("Use the project's login"),
                    ),
                  TextButton(
                    onPressed: widget.onSkip,
                    child: const Text('Skip for now'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
