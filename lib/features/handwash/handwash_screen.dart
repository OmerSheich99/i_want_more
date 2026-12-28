import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../core/services/tts_service.dart';
import '../../data/seed_data.dart';
import '../../models/handwash_step.dart';
import '../meal/meal_controller.dart';
import 'widgets/staff_exit_button.dart';
import 'widgets/transition_strip.dart';

/// Arguments of the handwashing route.
class HandwashArgs {
  const HandwashArgs({required this.childId, required this.phase});

  final String childId;
  final HandwashPhase phase;
}

/// S04 · Handwashing sequence in child mode, "before" or "after" the meal
/// (PRD F1, FR-1.5 – FR-1.10, FR-1.12, FR-1.13, FR-1.15).
class HandwashScreen extends StatefulWidget {
  const HandwashScreen({super.key, required this.args});

  final HandwashArgs args;

  /// Taps on "next" closer than this are ignored (AC-1.13).
  static const Duration tapLock = Duration(milliseconds: 300);

  @override
  State<HandwashScreen> createState() => _HandwashScreenState();
}

class _HandwashScreenState extends State<HandwashScreen> {
  final List<HandwashStep> _steps = SeedData.handwashSteps;
  int _index = 0;
  bool _locked = false;
  bool _finishing = false;
  Timer? _unlock;
  late final TtsService _tts = context.read<TtsService>();

  HandwashStep get _step => _steps[_index];
  bool get _isLast => _index == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  @override
  void dispose() {
    _unlock?.cancel();
    super.dispose();
  }

  /// Called when leaving starts, not in dispose(): that runs only after the
  /// closing animation and could cut off speech started meanwhile on the next
  /// screen (PRD F4, FR-4.15).
  void _stopSpeech() => _tts.stop();

  void _speak() => _tts.speak(_step.text);

  void _onNext() {
    if (_locked || _finishing) return;
    _locked = true;
    _unlock = Timer(HandwashScreen.tapLock, () => _locked = false);
    if (_isLast) {
      _finish(skipped: false);
      return;
    }
    setState(() => _index++);
    _speak();
  }

  Future<void> _finish({required bool skipped}) async {
    if (_finishing) return;
    _finishing = true;
    final args = widget.args;
    await context.read<MealController>().completeHandwash(
      args.childId,
      args.phase,
      skipped: skipped,
    );
    if (!mounted) return;
    _stopSpeech();
    if (args.phase == HandwashPhase.before) {
      // FR-1.10: after "before" the child goes to the choice board (F2).
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.choiceBoard,
        arguments: args.childId,
      );
    } else {
      // FR-1.12: after "after" back to the meal children screen.
      Navigator.pop(context);
    }
  }

  void _onStaffAction(StaffExitAction action) {
    switch (action) {
      case StaffExitAction.resume:
        break;
      case StaffExitAction.backToList:
        _stopSpeech();
        Navigator.pop(context);
      case StaffExitAction.skip:
        _finish(skipped: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false, // child mode: system back is blocked (FR-1.13, AC-1.8)
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: AppTheme.minStaffButton),
                    Expanded(
                      child: Center(
                        child: TransitionStrip(phase: widget.args.phase),
                      ),
                    ),
                    StaffExitButton(onAction: _onStaffAction),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'שלב ${_step.order} מתוך ${_steps.length}',
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF666666),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio: 1.4,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(_step.icon, color: scheme.primary),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        tooltip: 'השמע שוב',
                        iconSize: 40,
                        onPressed: _speak,
                        icon: const Icon(Icons.volume_up),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _step.text,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: 240,
                  height: AppTheme.minChildTile,
                  child: FilledButton(
                    onPressed: _onNext,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(_isLast ? 'סיימתי' : 'הבא'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
