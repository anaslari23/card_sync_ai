import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class SpeechToTextUI extends StatefulWidget {
  final Function(String)? onTextRecognized;
  final Color? primaryColor;
  final IconData? micIcon;
  final double? iconSize;
  final String? hintText;
  final bool fullScreen;
  final String? title;
  final Duration silenceTimeout;
  final bool joinMode;
  final int accuracyLevel;
  final bool enableTts;
  final double ttsSpeed;
  final double ttsPitch;
  final String ttsLanguage;

  const SpeechToTextUI({
    super.key,
    this.onTextRecognized,
    this.primaryColor,
    this.micIcon,
    this.iconSize = 30.0,
    this.hintText = 'Tap the microphone and start speaking',
    this.fullScreen = true,
    this.title = 'Voice Recognition',
    this.silenceTimeout = const Duration(seconds: 2),
    this.joinMode = false,
    this.accuracyLevel = 1, // 1 = normal, 2 = high, 3 = very high
    this.enableTts = true,
    this.ttsSpeed = 0.5,
    this.ttsPitch = 1.0,
    this.ttsLanguage = 'en-US',
  });

  @override
  State<SpeechToTextUI> createState() => _SpeechToTextUIState();
}

class _SpeechToTextUIState extends State<SpeechToTextUI>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _text = '';
  String _allText = ''; // New field to store all recognized text
  String _statusMessage = '';
  bool _isInitialized = false;
  bool _hasError = false;
  double _confidence = 0.0;
  Timer? _listenTimer;
  late AnimationController _animationController;
  final List<double> _soundWaveHeights = List.generate(20, (_) => 0.0);
  Timer? _waveTimer;
  Timer? _silenceTimer;
  String _lastRecognizedText = '';
  DateTime _lastSpeechDetected = DateTime.now();
  bool _isSilenceDetected = false;
  int _silenceCounter = 0;

  // Added state tracking
  bool _isPaused = false;

  // Add buffer for text during pause
  String _bufferedText = '';

  // Additional state variables for enhanced functionality
  bool _isJoinModeEnabled = false;
  String _previousSessionText = '';
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  bool _showSettings = false;

  // Text-to-speech fields
  late FlutterTts _flutterTts;
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _isJoinModeEnabled = widget.joinMode;

    // Initialize text-to-speech
    if (widget.enableTts) {
      _initTts();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    _listenTimer?.cancel();
    _waveTimer?.cancel();
    _silenceTimer?.cancel();
    _speech.cancel();
    _speech.stop();
    _animationController.dispose();

    // Stop TTS and dispose
    if (widget.enableTts) {
      _flutterTts.stop();
    }

    super.dispose();
  }

  /// Initialize speech recognition functionality
  Future<void> _initSpeech() async {
    try {
      _isInitialized = await _speech.initialize(
        onStatus: _onSpeechStatusChanged,
        onError: _onSpeechError,
      );

      setState(() {
        _statusMessage =
            _isInitialized ? 'Ready' : 'Speech recognition not available';
        _hasError = !_isInitialized;
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error initializing: $e';
        _hasError = true;
      });
    }
  }

  /// Initialize text-to-speech engine
  Future<void> _initTts() async {
    try {
      _flutterTts = FlutterTts();
      await _flutterTts.setLanguage(widget.ttsLanguage);
      await _flutterTts.setSpeechRate(widget.ttsSpeed);
      await _flutterTts.setPitch(widget.ttsPitch);

      _flutterTts.setCompletionHandler(() {
        if (mounted) {
          setState(() {
            _isSpeaking = false;
          });
        }
      });
    } catch (e) {
      print('Error initializing TTS: $e');
    }
  }

  /// Handle changes in speech recognition status
  void _onSpeechStatusChanged(String status) {
    setState(() {
      _statusMessage = status;
      if (status == 'notListening') {
        _isListening = false;
      }
    });
  }

  /// Handle speech recognition errors
  void _onSpeechError(dynamic error) {
    setState(() {
      _statusMessage = 'Error: $error';
      _hasError = true;
      _isListening = false;
    });
    _stopWaveAnimation();
    _stopSilenceDetection();
  }

  /// Start speech recognition
  Future<void> _startListening() async {
    if (!_isInitialized) {
      await _initSpeech();
      if (!_isInitialized) return;
    }

    // Save current text if join mode is enabled
    if (_isJoinModeEnabled && _text.isNotEmpty) {
      _previousSessionText = _text;
    }

    setState(() {
      _hasError = false;
      _isListening = true;
      _isPaused = false;
      if (!_isJoinModeEnabled) {
        _text = ''; // Only clear current text if join mode is disabled
      }
      _lastRecognizedText = '';
      _isSilenceDetected = false;
      _silenceCounter = 0;
    });

    _startWaveAnimation();
    _animationController.repeat(reverse: true);
    _lastSpeechDetected = DateTime.now();

    // Configure speech recognition based on accuracy level
    await _speech.listen(
      onResult: _onSpeechResult,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 5),
      partialResults: true,
      localeId: 'en_US',
      cancelOnError: true,
      listenMode: _getListenMode(),
    );

    // Start silence detection
    _startSilenceDetection();

    // Set a timeout for listening (maximum duration)
    _listenTimer = Timer(const Duration(seconds: 30), () {
      if (_isListening) {
        _stopListening(reason: 'Listening timed out');
      }
    });
  }

  /// Get listen mode based on accuracy level
  stt.ListenMode _getListenMode() {
    switch (widget.accuracyLevel) {
      case 3:
        return stt.ListenMode.dictation;
      case 2:
        return stt.ListenMode.confirmation;
      case 1:
      default:
        return stt.ListenMode.confirmation;
    }
  }

  /// Pause speech recognition - custom implementation since SpeechToText doesn't support native pause
  Future<void> _pauseListening() async {
    if (!_isListening || _isPaused) return;

    // Save current text to buffer
    _bufferedText = _text;
    _silenceTimer?.cancel();

    // Stop the listening session but keep UI in "paused" state
    await _speech.stop();

    setState(() {
      _isPaused = true;
      // Keep _isListening true to maintain UI state
    });

    // Slow down the wave animation but don't stop it
    _waveTimer?.cancel();
    _waveTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (mounted) {
        setState(() {
          for (int i = 0; i < _soundWaveHeights.length; i++) {
            _soundWaveHeights[i] = math.Random().nextDouble() * 0.3;
          }
        });
      }
    });

    _animationController.stop();
  }

  /// Resume speech recognition - custom implementation since SpeechToText doesn't support native resume
  Future<void> _resumeListening() async {
    if (!_isListening || !_isPaused) return;

    setState(() {
      _isPaused = false;
      _isSilenceDetected = false;
    });

    // Restore normal wave animation
    _startWaveAnimation();
    _animationController.repeat(reverse: true);
    _lastSpeechDetected = DateTime.now();

    // Start a new listening session
    await _speech.listen(
      onResult: _onSpeechResult,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 5),
      partialResults: true,
      localeId: 'en_US',
      cancelOnError: true,
      listenMode: stt.ListenMode.confirmation,
    );

    // Restart silence detection
    _startSilenceDetection();
  }

  /// Stop speech recognition
  Future<void> _stopListening({String? reason}) async {
    _listenTimer?.cancel();
    _stopSilenceDetection();
    await _speech.stop();

    if (mounted) {
      setState(() {
        _isListening = false;
        _isPaused = false;
        _bufferedText = ''; // Clear buffered text
        if (reason != null) {
          _statusMessage = reason;
        }
      });
    }

    _stopWaveAnimation();
    _animationController.reverse();
  }

  /// Process speech recognition results with enhanced text handling
  void _onSpeechResult(SpeechRecognitionResult result) {
    String recognizedText = result.recognizedWords;
    bool hasNewContent =
        recognizedText != _lastRecognizedText && recognizedText.isNotEmpty;

    // Handle different text joining scenarios
    if (_bufferedText.isNotEmpty) {
      // If we're resuming from pause, prepend the buffered text
      recognizedText = "$_bufferedText $recognizedText";
      _bufferedText = '';
    } else if (_isJoinModeEnabled && _previousSessionText.isNotEmpty) {
      // In join mode, prepend previous session text for display, but only once
      if (!_text.startsWith(_previousSessionText)) {
        recognizedText =
            "${_previousSessionText.trim()} ${recognizedText.trim()}";
        _previousSessionText = ''; // Clear to avoid adding repeatedly
      }
    }

    setState(() {
      _text = recognizedText;
      _confidence = result.confidence;

      // If we have new text, reset the silence counter
      if (hasNewContent) {
        _lastSpeechDetected = DateTime.now();
        _isSilenceDetected = false;
        _silenceCounter = 0;
        _lastRecognizedText = recognizedText;
      }
    });

    // Add to accumulated text when we get final results
    if (result.finalResult && recognizedText.isNotEmpty) {
      _appendToAllText(recognizedText);

      if (widget.onTextRecognized != null) {
        widget.onTextRecognized!(recognizedText);
      }
    }
  }

  /// Append new text to the accumulated text field
  void _appendToAllText(String newText) {
    setState(() {
      if (_allText.isEmpty) {
        _allText = newText;
      } else {
        _allText = "$_allText\n\n$newText";
      }

      // Update the text controller
      _textController.text = _allText;

      // Scroll to the bottom of the text field
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  /// Clear all text
  void _clearText() {
    setState(() {
      _text = '';
      _allText = '';
      _textController.clear();
      _confidence = 0.0;
      _previousSessionText = '';
    });
  }

  /// Speak the recognized text
  Future<void> _speakText(String text) async {
    if (!widget.enableTts || text.isEmpty) return;

    if (_isSpeaking) {
      await _stopSpeaking();
    }

    setState(() {
      _isSpeaking = true;
    });

    await _flutterTts.speak(text);
  }

  /// Stop speaking
  Future<void> _stopSpeaking() async {
    if (!widget.enableTts) return;

    await _flutterTts.stop();
    setState(() {
      _isSpeaking = false;
    });
  }

  void _startWaveAnimation() {
    // Generate animated sound wave effect
    _waveTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (mounted) {
        setState(() {
          for (int i = 0; i < _soundWaveHeights.length; i++) {
            _soundWaveHeights[i] =
                math.Random().nextDouble() * (_isListening ? 1.0 : 0.2);
          }
        });
      }
    });
  }

  void _stopWaveAnimation() {
    _waveTimer?.cancel();
    if (mounted) {
      setState(() {
        for (int i = 0; i < _soundWaveHeights.length; i++) {
          _soundWaveHeights[i] = 0.0;
        }
      });
    }
  }

  void _startSilenceDetection() {
    _silenceTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (!_isListening) {
        timer.cancel();
        return;
      }

      // Check if there's been silence for the timeout duration
      final silenceDuration = DateTime.now().difference(_lastSpeechDetected);
      if (silenceDuration > widget.silenceTimeout && _text.isNotEmpty) {
        _silenceCounter++;

        // Show visual indicator that we're detecting silence
        setState(() {
          _isSilenceDetected = true;
        });

        // Remove auto-stop functionality, just keep silence indication
        // After 3 consecutive silence detections (1.5 seconds), stop listening
        // if (_silenceCounter >= 3) {
        //   _stopListening(reason: 'Speech completed');
        //
        //   // Make sure the final result gets processed
        //   if (widget.onTextRecognized != null && _text.isNotEmpty) {
        //     widget.onTextRecognized!(_text);
        //   }
        // }
      } else {
        setState(() {
          _isSilenceDetected = false;
        });
      }
    });
  }

  void _stopSilenceDetection() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _silenceCounter = 0;
    _isSilenceDetected = false;
  }

  /// Toggle join mode for text sessions
  void _toggleJoinMode() {
    setState(() {
      _isJoinModeEnabled = !_isJoinModeEnabled;
    });
  }

  /// Copy text to clipboard
  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text)).then((_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied to clipboard'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  /// Build control buttons for different states
  Widget _buildControlButtons(Color primaryColor) {
    if (!_isListening) {
      // Not recording - show start button
      return _buildControlButton(
        onTap: _startListening,
        color: primaryColor,
        icon: Icons.mic,
        label: 'Tap to start',
      );
    } else if (_isPaused) {
      // Paused - show resume and stop buttons
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildControlButton(
            onTap: _resumeListening,
            color: Colors.green,
            icon: Icons.play_arrow,
            label: 'Resume',
            size: 60,
          ),
          const SizedBox(width: 40),
          _buildControlButton(
            onTap: _stopListening,
            color: Colors.red,
            icon: Icons.stop,
            label: 'Stop',
            size: 60,
          ),
        ],
      );
    } else if (_isSilenceDetected) {
      // Silence detected - show auto-stopping warning
      return _buildControlButton(
        onTap: _stopListening,
        color: Colors.amber[600]!,
        icon: Icons.timer,
        label: 'Auto-stopping soon...',
      );
    } else {
      // Recording - show pause and stop buttons
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildControlButton(
            onTap: _pauseListening,
            color: Colors.orange,
            icon: Icons.pause,
            label: 'Pause',
            size: 60,
          ),
          const SizedBox(width: 40),
          _buildControlButton(
            onTap: _stopListening,
            color: Colors.red,
            icon: Icons.stop,
            label: 'Stop',
            size: 60,
          ),
        ],
      );
    }
  }

  Widget _buildControlButton({
    required Function() onTap,
    required Color color,
    required IconData icon,
    required String label,
    double? size = 80,
    bool showLabel = true, // Add this parameter with default value
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              final bool isActive = _isListening && !_isPaused;
              final scale =
                  1.0 + (isActive ? _animationController.value * 0.1 : 0);
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: _isPaused ? color.withOpacity(0.7) : color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(_isListening ? 0.4 : 0.1),
                        blurRadius: _isListening ? 20 : 10,
                        spreadRadius: _isListening ? 5 : 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: (size ?? 80) * 0.5,
                  ),
                ),
              );
            },
          ),
        ),
        if (showLabel) ...[
          // Already had this conditional, now the parameter exists
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 14,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSoundWaves(Color color) {
    return SizedBox(
      height: 80,
      child: Column(
        children: [
          // Status indicator during recording
          if (_isListening)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                _isPaused
                    ? 'Recording paused'
                    : _isSilenceDetected
                        ? 'Silence detected, stopping soon...'
                        : 'Recording...',
                style: TextStyle(
                  color: _isPaused
                      ? Colors.orange[700]
                      : _isSilenceDetected
                          ? Colors.amber[700]
                          : Colors.green[700],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

          // Sound waves
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(_soundWaveHeights.length, (index) {
                double height = 10 + (_soundWaveHeights[index] * 70);

                // Adjust wave heights based on state
                if (_isPaused) {
                  height = height * 0.3;
                } else if (_isSilenceDetected) {
                  height = height * 0.5;
                }

                Color waveColor;
                if (_isPaused) {
                  waveColor = Colors.orange
                      .withOpacity(0.3 + _soundWaveHeights[index] * 0.2);
                } else if (_isSilenceDetected) {
                  waveColor = Colors.amber
                      .withOpacity(0.3 + _soundWaveHeights[index] * 0.3);
                } else {
                  waveColor =
                      color.withOpacity(0.5 + _soundWaveHeights[index] * 0.5);
                }

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 50),
                  width: 4,
                  height: height,
                  decoration: BoxDecoration(
                    color: waveColor,
                    borderRadius: BorderRadius.circular(5),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  /// Build the large text field for accumulated text
  Widget _buildLargeTextField(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 200),
      margin: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: TextField(
        controller: _textController,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        style: const TextStyle(fontSize: 16, height: 1.5),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(
            color: Colors.grey[500],
            fontStyle: FontStyle.italic,
          ),
          contentPadding: const EdgeInsets.all(16),
          border: InputBorder.none,
        ),
      ),
    );
  }

  /// Build the fixed control panel at the bottom
  Widget _buildFixedControlPanel(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, -2),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Status text (if listening)
          if (_isListening)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _isPaused
                    ? 'Recording paused'
                    : _isSilenceDetected
                        ? 'Silence detected'
                        : 'Recording...',
                style: TextStyle(
                  color: _isPaused
                      ? Colors.orange[700]
                      : _isSilenceDetected
                          ? Colors.amber[700]
                          : Colors.green[700],
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),

          // Simple row with three sections
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left side - utility buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: _clearText,
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Clear text',
                    iconSize: 22,
                  ),
                  IconButton(
                    onPressed: _toggleJoinMode,
                    icon:
                        Icon(_isJoinModeEnabled ? Icons.link : Icons.link_off),
                    tooltip:
                        _isJoinModeEnabled ? 'Join mode ON' : 'Join mode OFF',
                    color: _isJoinModeEnabled ? primaryColor : null,
                    iconSize: 22,
                  ),
                  if (widget.enableTts && _allText.isNotEmpty)
                    IconButton(
                      icon: Icon(
                        _isSpeaking ? Icons.volume_off : Icons.volume_up,
                        color: _isSpeaking ? Colors.blue : null,
                      ),
                      onPressed: () =>
                          _isSpeaking ? _stopSpeaking() : _speakText(_allText),
                      tooltip: _isSpeaking ? 'Stop speaking' : 'Speak text',
                      iconSize: 22,
                    ),
                ],
              ),

              // Center - main recording control
              _buildMainControlButton(primaryColor),

              // Right side - settings and copy
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _showSettings = !_showSettings;
                      });
                    },
                    icon: const Icon(Icons.settings),
                    tooltip: 'Settings',
                    iconSize: 22,
                  ),
                  if (_allText.isNotEmpty)
                    IconButton(
                      onPressed: () => _copyToClipboard(_allText),
                      icon: const Icon(Icons.content_copy),
                      tooltip: 'Copy all text',
                      iconSize: 22,
                    ),
                ],
              ),
            ],
          ),

          // Settings panel (collapsible) - unchanged
          if (_showSettings)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recognition Accuracy',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      // Simple accuracy level toggles
                      _buildAccuracyButton(1, 'Normal', primaryColor),
                      const SizedBox(width: 8),
                      _buildAccuracyButton(2, 'High', primaryColor),
                      const SizedBox(width: 8),
                      _buildAccuracyButton(3, 'Very High', primaryColor),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Join Mode:'),
                      const SizedBox(width: 8),
                      Switch(
                        value: _isJoinModeEnabled,
                        onChanged: (value) {
                          setState(() {
                            _isJoinModeEnabled = value;
                          });
                        },
                        activeColor: primaryColor,
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _showSettings = false;
                          });
                        },
                        icon: const Icon(Icons.check),
                        label: const Text('Done'),
                      ),
                    ],
                  ),
                  // Text-to-speech settings
                  if (widget.enableTts) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Text-to-Speech',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('Speed:'),
                        Expanded(
                          child: Slider(
                            value: widget.ttsSpeed,
                            min: 0.1,
                            max: 1.0,
                            divisions: 9,
                            label: widget.ttsSpeed.toString(),
                            onChanged: (value) async {
                              // Here you would implement setting updates
                              // In a real app this would need to be persisted
                              await _flutterTts.setSpeechRate(value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Build the main control button based on current state
  Widget _buildMainControlButton(Color primaryColor) {
    // Not listening - show single mic button
    if (!_isListening) {
      return SizedBox(
        width: 60,
        height: 60,
        child: FloatingActionButton(
          heroTag: 'stt_mic_btn',
          onPressed: _startListening,
          backgroundColor: primaryColor,
          child: const Icon(Icons.mic, size: 28),
        ),
      );
    }

    // Paused - show resume and stop buttons
    if (_isPaused) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: FloatingActionButton(
              heroTag: 'stt_resume_btn',
              onPressed: _resumeListening,
              backgroundColor: Colors.green,
              child: const Icon(Icons.play_arrow),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 48,
            height: 48,
            child: FloatingActionButton(
              heroTag: 'stt_stop_paused_btn',
              onPressed: _stopListening,
              backgroundColor: Colors.red,
              child: const Icon(Icons.stop),
            ),
          ),
        ],
      );
    }

    // Active recording - show pause and stop buttons only (no auto-stop behavior)
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 48,
          height: 48,
          child: FloatingActionButton(
            heroTag: 'stt_pause_btn',
            onPressed: _pauseListening,
            backgroundColor: Colors.orange,
            child: const Icon(Icons.pause),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          height: 48,
          child: FloatingActionButton(
            heroTag: 'stt_stop_active_btn',
            onPressed: _stopListening,
            backgroundColor: Colors.red,
            child: const Icon(Icons.stop),
          ),
        ),
      ],
    );
  }

  Widget _buildAccuracyButton(int level, String label, Color primaryColor) {
    final isSelected = widget.accuracyLevel == level;
    return Expanded(
      child: ElevatedButton(
        onPressed: () {
          // In a real app, you would implement this to change the accuracy level
          // This would need to be stored in settings or passed back to parent widget
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected ? primaryColor : Colors.grey[300],
          foregroundColor: isSelected ? Colors.white : Colors.black87,
          padding: const EdgeInsets.symmetric(vertical: 8),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _buildContent(BuildContext context, Color primaryColor) {
    return Stack(
      children: [
        // Scrollable content area
        Positioned.fill(
          bottom: 100, // Leave space for the control panel
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Sound wave visualization
                  if (_isListening || _soundWaveHeights.any((h) => h > 0))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20.0),
                      child: _buildSoundWaves(primaryColor),
                    ),

                  // Status indicator
                  AnimatedOpacity(
                    opacity: _statusMessage.isNotEmpty ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        _statusMessage,
                        style: TextStyle(
                          color: _hasError ? Colors.red : Colors.grey[600],
                          fontStyle: FontStyle.italic,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),

                  // Large text field for accumulated text
                  _buildLargeTextField(context),

                  // Current recognition display
                  if (_isListening && _text.isNotEmpty)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: double.infinity,
                      padding: const EdgeInsets.all(16.0),
                      margin: const EdgeInsets.only(bottom: 20.0),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(color: Colors.blue[200]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Currently recognizing:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _text,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.4,
                            ),
                          ),
                          if (_confidence > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 10.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: _confidence,
                                      backgroundColor: Colors.grey[300],
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          primaryColor),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Confidence: ${(_confidence * 100).toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),

                  // Bottom padding
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ),

        // Fixed control panel at bottom
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _buildFixedControlPanel(primaryColor),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).primaryColor;

    if (widget.fullScreen) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.title!),
          backgroundColor: primaryColor.withOpacity(0.9),
          elevation: 0,
          centerTitle: true,
          actions: [
            TextButton(
              onPressed: () {
                final result = _textController.text.trim();
                if (result.isNotEmpty) {
                  Navigator.of(context).pop(result);
                } else {
                  Navigator.of(context).pop();
                }
              },
              child: const Text(
                'Done',
                style:
                    TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: _buildContent(context, primaryColor),
        ),
        resizeToAvoidBottomInset: false,
      );
    } else {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: _buildContent(context, primaryColor),
      );
    }
  }
}
