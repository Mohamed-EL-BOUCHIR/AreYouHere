import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SpeechTestScreen extends StatefulWidget {
  const SpeechTestScreen({super.key});

  @override
  State<SpeechTestScreen> createState() => _SpeechTestScreenState();
}

class _SpeechTestScreenState extends State<SpeechTestScreen> {
  final SpeechToText _speech = SpeechToText();

  bool _isInitialized = false;
  bool _isListening = false;
  bool _isInitializing = false;

  String _recognizedText = '';
  String _status = 'Service vocal non initialisé';
  String _error = '';
  String? _localeId;

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  // Initialiser le service de reconnaissance vocale.
  Future<void> _initializeSpeech() async {
    if (_isInitialized || _isInitializing) return;

    setState(() {
      _isInitializing = true;
      _error = '';
      _status = 'Initialisation du service vocal...';
    });

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;

          setState(() {
            _status = status;
            _isListening = status == 'listening';
          });
        },
        onError: (error) {
          if (!mounted) return;

          setState(() {
            _error = error.errorMsg;
            _isListening = false;
          });
        },
      );

      if (!mounted) return;

      if (!available) {
        setState(() {
          _isInitialized = false;
          _status = 'Service vocal indisponible';
          _error =
              'Vérifiez le microphone et le service de reconnaissance vocale.';
        });
        return;
      }

      // Chercher une langue française disponible sur le téléphone.
      final locales = await _speech.locales();

      LocaleName? frenchLocale;

      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('fr')) {
          frenchLocale = locale;
          break;
        }
      }
      final systemLocale = await _speech.systemLocale();

      if (!mounted) return;

      setState(() {
        _isInitialized = true;
        _localeId = frenchLocale?.localeId ?? systemLocale?.localeId;
        _status = 'Service vocal prêt';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _status = 'Erreur d’initialisation';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
      }
    }
  }

  // Recevoir les résultats de reconnaissance.
  void _onSpeechResult(dynamic result) {
    if (!mounted) return;

    setState(() {
      _recognizedText = result.recognizedWords;
    });
  }

  // Démarrer l'écoute.
  Future<void> _startListening() async {
    if (!_isInitialized || _isListening) return;

    setState(() {
      _recognizedText = '';
      _error = '';
      _status = 'Démarrage de l’écoute...';
    });

    try {
      await _speech.listen(
        onResult: _onSpeechResult,
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _status = 'Impossible de démarrer l’écoute';
        _isListening = false;
      });
    }
  }

  // Arrêter l'écoute.
  Future<void> _stopListening() async {
    await _speech.stop();

    if (!mounted) return;

    setState(() {
      _isListening = false;
      _status = 'Écoute arrêtée';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Test de reconnaissance vocale')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      size: 55,
                      color: _isListening ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _status,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_localeId != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Langue : $_localeId',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Text(
              'Texte reconnu',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 10),

            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _recognizedText.isEmpty
                        ? 'Votre réponse apparaîtra ici...'
                        : _recognizedText,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ),
            ),

            if (_error.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_error, style: const TextStyle(color: Colors.red)),
            ],

            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: _isInitializing
                  ? null
                  : _isInitialized
                  ? null
                  : _initializeSpeech,
              icon: const Icon(Icons.settings_voice),
              label: Text(
                _isInitializing
                    ? 'Initialisation...'
                    : _isInitialized
                    ? 'Service initialisé'
                    : 'Initialiser le service vocal',
              ),
            ),

            const SizedBox(height: 10),

            FilledButton.icon(
              onPressed: _isInitialized && !_isListening
                  ? _startListening
                  : null,
              icon: const Icon(Icons.mic),
              label: const Text('Commencer à parler'),
            ),

            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: _isListening ? _stopListening : null,
              icon: const Icon(Icons.stop),
              label: const Text('Arrêter'),
            ),
          ],
        ),
      ),
    );
  }
}
