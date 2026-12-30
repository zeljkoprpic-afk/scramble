import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/audio/audio_service.dart';
import '../../core/audio/sound_effect.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/storage/app_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../game/game_config.dart';
import '../../game/game_engine.dart';
import '../../game/game_models.dart';
import '../../game/game_painter.dart';
import '../../game/stage_generator.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/neon_button.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.storage,
    required this.settings,
    required this.highScore,
  });

  final AppStorage storage;
  final SettingsController settings;
  final int highScore;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GameEngine _engine;
  late final GamePainter _painter;
  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode(debugLabel: 'scramble_game');
  final Set<LogicalKeyboardKey> _pressedKeys = {};
  Duration _lastElapsed = Duration.zero;
  late GamePhase _lastPhase;
  int _runId = 0;
  int? _dragPointer;
  Offset _dragLast = Offset.zero;
  bool _padLaser = false;
  bool _padBomb = false;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _runId = _newRunId();
    _engine = GameEngine(
      settings: widget.settings.settings,
      highScore: widget.highScore,
    );
    _painter = GamePainter(_engine);
    _lastPhase = _engine.phase;

    final audio = AudioService.instance;
    _engine.onLaser = () => audio.play(SoundEffect.laser);
    _engine.onBomb = () => audio.play(SoundEffect.bomb);
    _engine.onExplosion = () => audio.play(SoundEffect.explosion);
    _engine.onPlayerHit = () {
      audio.play(SoundEffect.playerHit);
      _haptic(HapticFeedback.heavyImpact);
    };
    _engine.onPickup = () {
      audio.play(SoundEffect.pickup);
      _haptic(HapticFeedback.selectionClick);
    };
    _engine.onLowFuel = () => audio.play(SoundEffect.lowFuel);
    _engine.onStageClear = () => audio.play(SoundEffect.stageClear);
    _engine.onRocket = () {
      audio.play(SoundEffect.rocket);
      _haptic(HapticFeedback.heavyImpact);
    };
    _engine.onExtraLife = () => audio.play(SoundEffect.extraLife);
    _engine.onGameOver = () => audio.play(SoundEffect.gameOver);

    widget.settings.addListener(_onSettingsChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_enableWakelock());
    unawaited(_enterImmersive());
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _persistRecord();
    AudioService.instance.stopAll();
    _ticker.dispose();
    widget.settings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_disableWakelock());
    _focusNode.dispose();
    _engine.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Životni ciklus
  // ---------------------------------------------------------------------------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _engine.pause();
      _afterPhaseChange();
    }
  }

  int _newRunId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    return now > _runId ? now : _runId + 1;
  }

  void _persistRecord() {
    final score = _engine.score;
    if (score <= 0) return;
    // Ista partija se više puta sprema (pauza, izlazak, game over), ali
    // zahvaljujući _runId u povijesti uvijek ostaje samo jedan zapis.
    unawaited(
      widget.storage.recordScore(
        runId: _runId,
        score: score,
        stage: _engine.stageIndex + 1,
        loop: _engine.loop,
      ),
    );
  }

  void _onSettingsChanged() {
    _engine.applySettings(widget.settings.settings);
  }

  void _haptic(Future<void> Function() feedback) {
    if (!widget.settings.haptics) return;
    unawaited(feedback().catchError((Object _) {}));
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } on Object {
      // Nije dostupno na svim platformama; igra radi i bez toga.
    }
  }

  Future<void> _disableWakelock() async {
    try {
      await WakelockPlus.disable();
    } on Object {
      // Ignoriraj — nema utjecaja na igru.
    }
  }

  Future<void> _enterImmersive() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } on Object {
      // Ne podržava svaki test/uređaj; nije kritično.
    }
  }

  // ---------------------------------------------------------------------------
  // Petlja igre
  // ---------------------------------------------------------------------------

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1000000).clamp(
      0.0,
      0.05,
    );
    _lastElapsed = elapsed;
    _engine.update(dt);
    _afterPhaseChange();
  }

  void _afterPhaseChange() {
    final phase = _engine.phase;
    if (phase == _lastPhase) return;
    _lastPhase = phase;
    if (phase == GamePhase.paused) {
      _persistRecord();
      AudioService.instance.stopAll();
    } else if (phase == GamePhase.gameOver) {
      _persistRecord();
      unawaited(_disableWakelock());
      if (_engine.newRecord) {
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 650), () {
            AudioService.instance.play(SoundEffect.record);
          }),
        );
      }
    } else if (phase == GamePhase.playing) {
      _syncInput();
      unawaited(_enableWakelock());
      _focusNode.requestFocus();
    }
    if (mounted) setState(() {});
  }

  void _togglePause() {
    switch (_engine.phase) {
      case GamePhase.playing:
        _engine.pause();
      case GamePhase.paused:
        _engine.resume();
      case GamePhase.gameOver:
        return;
    }
    _afterPhaseChange();
  }

  void _resume() {
    _engine.resume();
    _afterPhaseChange();
  }

  void _restart() {
    _persistRecord();
    _runId = _newRunId();
    _dragPointer = null;
    _pressedKeys.clear();
    _padLaser = false;
    _padBomb = false;
    _engine.startNewGame();
    _lastPhase = _engine.phase;
    _syncInput();
    unawaited(_enableWakelock());
    _focusNode.requestFocus();
    if (mounted) setState(() {});
  }

  void _goHome() {
    _persistRecord();
    if (_exiting) return;
    // PopScope s canPop: false blokira izravni pop, pa prvo dopustimo pop pa
    // ga izvedemo u sljedećem frameu.
    setState(() => _exiting = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  // ---------------------------------------------------------------------------
  // Tipkovnica
  // ---------------------------------------------------------------------------

  bool _isLeft(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA;

  bool _isRight(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD;

  bool _isUp(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW;

  bool _isDown(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS;

  bool _isMoveKey(LogicalKeyboardKey key) =>
      _isLeft(key) || _isRight(key) || _isUp(key) || _isDown(key);

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final isSpace = key == LogicalKeyboardKey.space;
    final isBomb = key == LogicalKeyboardKey.keyX;
    final isPause =
        key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape;

    if (event is KeyDownEvent) {
      if (_isMoveKey(key) || isSpace || isBomb) {
        if (_pressedKeys.add(key)) _syncInput();
        return KeyEventResult.handled;
      }
      if (isPause) {
        _togglePause();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        if (_engine.phase == GamePhase.paused) {
          _resume();
          return KeyEventResult.handled;
        }
        if (_engine.phase == GamePhase.gameOver) {
          _restart();
          return KeyEventResult.handled;
        }
      }
    } else if (event is KeyUpEvent) {
      if (_isMoveKey(key) || isSpace || isBomb) {
        if (_pressedKeys.remove(key)) _syncInput();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _syncInput() {
    final left = _pressedKeys.any(_isLeft);
    final right = _pressedKeys.any(_isRight);
    final up = _pressedKeys.any(_isUp);
    final down = _pressedKeys.any(_isDown);
    _engine.setMoveVector(
      (right ? 1 : 0) - (left ? 1 : 0) + 0.0,
      (down ? 1 : 0) - (up ? 1 : 0) + 0.0,
    );
    _engine.setFiring(
      _padLaser || _pressedKeys.contains(LogicalKeyboardKey.space),
    );
    _engine.setBombing(
      _padBomb || _pressedKeys.contains(LogicalKeyboardKey.keyX),
    );
  }

  void _setPadLaser(bool down) {
    _padLaser = down;
    _syncInput();
  }

  void _setPadBomb(bool down) {
    _padBomb = down;
    _syncInput();
  }

  // ---------------------------------------------------------------------------
  // Povlačenje prstom / mišem
  // ---------------------------------------------------------------------------

  void _onDragDown(PointerDownEvent event) {
    if (_dragPointer != null) return;
    _dragPointer = event.pointer;
    _dragLast = event.localPosition;
  }

  void _onDragMove(PointerMoveEvent event, Size size) {
    if (event.pointer != _dragPointer || size.isEmpty) return;
    final dx =
        (event.localPosition.dx - _dragLast.dx) * GameConfig.width / size.width;
    final dy =
        (event.localPosition.dy - _dragLast.dy) *
        GameConfig.height /
        size.height;
    _dragLast = event.localPosition;
    _engine.dragShip(dx, dy);
  }

  void _onDragEnd(PointerEvent event) {
    if (event.pointer == _dragPointer) _dragPointer = null;
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final phase = _engine.phase;
    final classic = widget.settings.classicLook;
    return PopScope(
      canPop: _exiting,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_engine.phase == GamePhase.playing) {
          _engine.pause();
          _afterPhaseChange();
        } else {
          _goHome();
        }
      },
      child: Scaffold(
        backgroundColor: classic ? Colors.black : AppColors.background,
        body: DecoratedBox(
          decoration: classic
              ? const BoxDecoration(color: Colors.black)
              : const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF070A18), Color(0xFF04060D)],
                  ),
                ),
          child: SafeArea(
            child: Focus(
              focusNode: _focusNode,
              autofocus: true,
              onKeyEvent: _onKeyEvent,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: GameConfig.width / GameConfig.height,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final size = constraints.biggest;
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                Listener(
                                  behavior: HitTestBehavior.opaque,
                                  onPointerDown: _onDragDown,
                                  onPointerMove: (event) =>
                                      _onDragMove(event, size),
                                  onPointerUp: _onDragEnd,
                                  onPointerCancel: _onDragEnd,
                                  child: ClipRect(
                                    child: RepaintBoundary(
                                      child: CustomPaint(painter: _painter),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 8,
                                  child: _PauseButton(
                                    onTap: () {
                                      AudioService.instance.play(
                                        SoundEffect.uiClick,
                                      );
                                      _togglePause();
                                    },
                                  ),
                                ),
                                Positioned(
                                  right: 106,
                                  bottom: 10,
                                  child: _HoldButton(
                                    label: 'BOMBA',
                                    icon: Icons.adjust_rounded,
                                    accent: AppColors.amber,
                                    size: 62,
                                    onChanged: _setPadBomb,
                                  ),
                                ),
                                Positioned(
                                  right: 14,
                                  bottom: 14,
                                  child: _HoldButton(
                                    label: 'LASER',
                                    icon: Icons.bolt_rounded,
                                    accent: AppColors.cyan,
                                    size: 82,
                                    onChanged: _setPadLaser,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  if (phase == GamePhase.paused)
                    _PauseOverlay(
                      onResume: _resume,
                      onRestart: _restart,
                      onHome: _goHome,
                    ),
                  if (phase == GamePhase.gameOver)
                    _GameOverOverlay(
                      engine: _engine,
                      onRestart: _restart,
                      onHome: _goHome,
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

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Pauza',
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.78),
        shape: CircleBorder(
          side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.4)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.all(7),
            child: Icon(Icons.pause_rounded, color: AppColors.cyan, size: 20),
          ),
        ),
      ),
    );
  }
}

/// Gumb koji reagira na držanje (više prstiju odjednom).
class _HoldButton extends StatefulWidget {
  const _HoldButton({
    required this.label,
    required this.icon,
    required this.accent,
    required this.size,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final double size;
  final ValueChanged<bool> onChanged;

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  int? _pointer;

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    setState(() => _pointer = event.pointer);
    widget.onChanged(true);
  }

  void _up(PointerEvent event) {
    if (_pointer != event.pointer) return;
    setState(() => _pointer = null);
    widget.onChanged(false);
  }

  @override
  Widget build(BuildContext context) {
    final active = _pointer != null;
    final size = widget.size;
    return Semantics(
      button: true,
      label: widget.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.accent.withValues(alpha: active ? 0.34 : 0.13),
            border: Border.all(
              color: widget.accent.withValues(alpha: active ? 0.95 : 0.55),
              width: active ? 2.4 : 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.accent.withValues(alpha: active ? 0.5 : 0.18),
                blurRadius: active ? 22 : 10,
                spreadRadius: active ? 2 : 0,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, color: widget.accent, size: size * 0.34),
              const SizedBox(height: 1),
              Text(
                widget.label,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: size >= 76 ? 10.5 : 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: Colors.white.withValues(alpha: 0.95),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.onResume,
    required this.onRestart,
    required this.onHome,
  });

  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return _OverlayScaffold(
      maxWidth: 640,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'PAUZA',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: 6,
              color: AppColors.cyan,
              shadows: [Shadow(color: AppColors.cyan, blurRadius: 22)],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Igra je zaustavljena',
            style: TextStyle(
              fontSize: 15,
              letterSpacing: 0.5,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              NeonButton(
                label: 'NASTAVI',
                icon: Icons.play_arrow_rounded,
                onPressed: onResume,
              ),
              NeonButton(
                label: 'ISPOČETKA',
                icon: Icons.replay_rounded,
                onPressed: onRestart,
                filled: false,
              ),
              NeonButton(
                label: 'POČETNA',
                icon: Icons.home_rounded,
                onPressed: onHome,
                filled: false,
                accent: AppColors.violet,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({
    required this.engine,
    required this.onRestart,
    required this.onHome,
  });

  final GameEngine engine;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final score = engine.score.toString().padLeft(6, '0');
    final best = engine.highScore.toString().padLeft(6, '0');
    final stage = engine.stageIndex + 1;

    return _OverlayScaffold(
      maxWidth: 600,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'IGRA ZAVRŠENA',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              color: AppColors.pink,
              shadows: [Shadow(color: AppColors.pink, blurRadius: 22)],
            ),
          ),
          if (engine.newRecord) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: 0.6),
                ),
              ),
              child: const Text(
                'NOVI REKORD',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: AppColors.amber,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'REZULTAT',
            style: TextStyle(
              fontFamily: 'Rajdhani',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 3,
              color: AppColors.muted,
            ),
          ),
          Text(
            score,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              color: Colors.white,
              shadows: [Shadow(color: AppColors.cyan, blurRadius: 24)],
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'FAZA $stage/${StageGenerator.stageCount}  •  '
            'KRUG ${engine.loop}  •  REKORD $best',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Rajdhani',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              NeonButton(
                label: 'NOVA IGRA',
                icon: Icons.refresh_rounded,
                onPressed: onRestart,
              ),
              NeonButton(
                label: 'POČETNA',
                icon: Icons.home_rounded,
                onPressed: onHome,
                filled: false,
                accent: AppColors.violet,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverlayScaffold extends StatelessWidget {
  const _OverlayScaffold({required this.child, this.maxWidth = 600});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.68),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
