import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const SimonGameApp());
}

class SimonGameApp extends StatelessWidget {
  const SimonGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simon Dice',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF0F4F8),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5E35B1), // Deep Purple
          brightness: Brightness.light,
        ),
      ),
      home: const SimonBoard(),
    );
  }
}

class SimonBoard extends StatefulWidget {
  const SimonBoard({super.key});

  @override
  State<SimonBoard> createState() => _SimonBoardState();
}

class _SimonBoardState extends State<SimonBoard> with TickerProviderStateMixin {
  // Game State
  List<int> sequence = [];
  List<int> userSequence = [];
  int level = 0;
  bool isPlayingSequence = false;
  bool isGameOver = false;

  // Audio Players - one for to keep low latency if needed, or just one common
  final AudioPlayer _player = AudioPlayer();

  // 0: Green, 1: Red, 2: Yellow, 3: Blue
  final List<Color> baseColors = [
    Colors.green[800]!,
    Colors.red[800]!,
    Colors.yellow[800]!,
    Colors.blue[800]!,
  ];

  final List<Color> activeColors = [
    Colors.greenAccent,
    Colors.redAccent,
    Colors.yellowAccent,
    Colors.blueAccent,
  ];

  // Helper to map index to sound file
  // Note: Ensure you have simon_0.mp3, simon_1.mp3, simon_2.mp3, simon_3.mp3 in assets/audio/
  // You can find free simon say sounds online.
  final List<String> soundFiles = [
    'audio/simon_0.mp3', // Green
    'audio/simon_1.mp3', // Red
    'audio/simon_2.mp3', // Yellow
    'audio/simon_3.mp3', // Blue
  ];

  int? activeIndex; // Currently lit button

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  // Play sound for a specific button
  Future<void> _playSound(int index) async {
    try {
      if (_player.state == PlayerState.playing) {
        await _player.stop();
      }
      await _player.play(AssetSource(soundFiles[index]));
    } catch (e) {
      debugPrint('Error al reproducir sonido: $e');
    }
  }

  Future<void> _playErrorSound() async {
    try {
      if (_player.state == PlayerState.playing) {
        await _player.stop();
      }
      // You can add a dedicated error.mp3 or specific tone
      // For now we just play a low tone or generic error feedback
      // _player.play(AssetSource('audio/error.mp3'));
    } catch (e) {
      debugPrint('Error al reproducir sonido de error: $e');
    }
  }

  // Start the game
  void startGame() {
    setState(() {
      sequence.clear();
      userSequence.clear();
      level = 1;
      isGameOver = false;
      isPlayingSequence = false;
    });
    _nextRound();
  }

  void _nextRound() async {
    userSequence.clear();
    // Add a new random step (0-3)
    sequence.add(Random().nextInt(4));

    setState(() {
      isPlayingSequence = true;
    });

    await Future.delayed(const Duration(milliseconds: 800));

    // Use a local copy to avoid ConcurrentModificationError if game is reset during loop
    final currentRoundSequence = List<int>.from(sequence);

    // Play the sequence for the user
    for (int index in currentRoundSequence) {
      // Stop if game over, reset (empty sequence), or widget disposed
      if (isGameOver || sequence.isEmpty || !mounted) break;

      await _flashButton(index);
      await Future.delayed(const Duration(milliseconds: 300));
    }

    if (mounted && sequence.isNotEmpty) {
      setState(() {
        isPlayingSequence = false;
      });
    }
  }

  Future<void> _flashButton(int index) async {
    setState(() {
      activeIndex = index;
    });

    _playSound(index);

    // Visual feedback duration
    await Future.delayed(const Duration(milliseconds: 400));
    setState(() {
      activeIndex = null;
    });
  }

  void _handleTap(int index) async {
    // Prevent interaction if game hasn't started (sequence is empty),
    // is currently playing the sequence, or is game over.
    if (sequence.isEmpty || isPlayingSequence || isGameOver) return;

    // Flash the tapped button momentarily
    setState(() {
      activeIndex = index;
    });
    _playSound(index);
    HapticFeedback.lightImpact();

    // Quick visual feedback for tap
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          activeIndex = null;
        });
      }
    });

    // Check logic
    if (sequence[userSequence.length] == index) {
      userSequence.add(index);

      if (userSequence.length == sequence.length) {
        // User completed the sequence correctly
        setState(() {
          level++;
        });
        await Future.delayed(const Duration(milliseconds: 1000));
        _nextRound();
      }
    } else {
      // Wrong input
      setState(() {
        isGameOver = true;
      });
      _playErrorSound();
      // Simple vibration for feedback if on mobile
      HapticFeedback.heavyImpact();
    }
  }

  void _resetGame() {
    setState(() {
      sequence.clear();
      userSequence.clear();
      level = 0;
      isGameOver = false;
      isPlayingSequence = false;
      activeIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center Content (Level & Instructions)
                  Column(
                    children: [
                      Text(
                        isGameOver ? 'Fin del Juego' : 'Ronda $level',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: isGameOver
                              ? Colors.redAccent
                              : const Color(0xFF1A1C1E),
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isGameOver
                            ? 'Toca Jugar para reiniciar'
                            : (isPlayingSequence ? 'Observa...' : 'Tu Turno'),
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  // Exit Button (Top Right) - Only visible during gameplay
                  if (sequence.isNotEmpty && !isGameOver)
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        onPressed: _resetGame,
                        icon: const Icon(Icons.close, size: 30),
                        color: Colors.grey,
                        tooltip: 'Salir de la partida',
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Game Board
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Container(
                        // Removed background decoration as requested
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  _buildButton(
                                    0,
                                    const BorderRadius.only(
                                      topLeft: Radius.circular(1000),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _buildButton(
                                    1,
                                    const BorderRadius.only(
                                      topRight: Radius.circular(1000),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  _buildButton(
                                    2,
                                    const BorderRadius.only(
                                      bottomLeft: Radius.circular(1000),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _buildButton(
                                    3,
                                    const BorderRadius.only(
                                      bottomRight: Radius.circular(1000),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ... (rest of controls)

            // Controls
            if (sequence.isEmpty || isGameOver)
              Padding(
                padding: const EdgeInsets.only(bottom: 50),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      onPressed: startGame,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primary, // Theme color
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 60,
                          vertical: 18,
                        ),
                        elevation: 5,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: const Text(
                        'JUGAR',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton(
                      onPressed: () {
                        if (Platform.isWindows) {
                          exit(0);
                        } else {
                          SystemNavigator.pop();
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blueGrey,
                        side: const BorderSide(color: Colors.blueGrey),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 50,
                          vertical: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: const Text(
                        'SALIR',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: 110), // Placeholder to keep layout stable
          ],
        ),
      ),
    );
  }

  Widget _buildButton(int index, BorderRadiusGeometry borderRadius) {
    bool isActive = activeIndex == index;

    return Expanded(
      child: GestureDetector(
        onTapDown: (_) =>
            !isPlayingSequence && !isGameOver ? _handleTap(index) : null,
        // Using onTapDown for immediate response in games is often better than onTapUp/onTap
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: isActive ? activeColors[index] : baseColors[index],
            borderRadius: borderRadius,
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: activeColors[index].withValues(alpha: 0.6),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      spreadRadius: 1,
                      offset: const Offset(2, 4),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}
