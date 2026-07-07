import 'package:flutter/material.dart';

import '../gemma_service.dart';
import 'camera_screen.dart';

enum _ModelState { checking, notDownloaded, downloading, ready, error }

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  _ModelState _state = _ModelState.checking;
  int _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkModel();
  }

  Future<void> _checkModel() async {
    setState(() => _state = _ModelState.checking);
    try {
      final installed = await GemmaService.instance.isModelInstalled();
      if (!mounted) return;
      setState(
        () =>
            _state = installed ? _ModelState.ready : _ModelState.notDownloaded,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _ModelState.error;
        _error = '$e';
      });
    }
  }

  Future<void> _download() async {
    setState(() {
      _state = _ModelState.downloading;
      _progress = 0;
    });
    try {
      await GemmaService.instance.downloadModel((progress) {
        if (mounted) setState(() => _progress = progress);
      });
      if (!mounted) return;
      setState(() => _state = _ModelState.ready);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _ModelState.error;
        _error = 'Download failed: $e';
      });
    }
  }

  void _start() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CameraScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 64,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.camera_enhance,
                    size: 96,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'SnapCount',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Snap a photo and let Gemma 4 E2B count what it sees — fully on-device.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 48),
                  ..._buildStateContent(theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStateContent(ThemeData theme) {
    switch (_state) {
      case _ModelState.checking:
        return const [
          Center(child: CircularProgressIndicator()),
          SizedBox(height: 16),
          Text(
            'Checking for the Gemma 4 E2B model…',
            textAlign: TextAlign.center,
          ),
        ];

      case _ModelState.notDownloaded:
        return [
          Text(
            'The Gemma 4 E2B model (~2.4 GB) is not on this device yet.\n'
            'Use Wi-Fi — this is a one-time download.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _download,
            icon: const Icon(Icons.download),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Download model (2.4 GB)'),
            ),
          ),
        ];

      case _ModelState.downloading:
        return [
          LinearProgressIndicator(value: _progress / 100),
          const SizedBox(height: 12),
          Text(
            'Downloading Gemma 4 E2B… $_progress %',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Keep the app open until the download finishes.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ];

      case _ModelState.ready:
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade400),
              const SizedBox(width: 8),
              const Text('Model downloaded and ready'),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _start,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'START',
                style: TextStyle(fontSize: 20, letterSpacing: 2),
              ),
            ),
          ),
        ];

      case _ModelState.error:
        return [
          Icon(Icons.error_outline, color: theme.colorScheme.error, size: 40),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _checkModel,
            child: const Text('Try again'),
          ),
        ];
    }
  }
}
