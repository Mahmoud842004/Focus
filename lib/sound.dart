import 'package:web/web.dart' as web;

web.AudioContext? _ctx;

/// Browsers only allow audio after a user gesture. Calling this from a click
/// or tap creates / resumes the audio engine so later alerts can play.
void primeAudio() {
  try {
    _ctx ??= web.AudioContext();
    if (_ctx!.state == 'suspended') {
      _ctx!.resume();
    }
  } catch (_) {
    // Audio not supported - ignore.
  }
}

/// Plays a short chime.
/// [sessionEnd] = true  -> three rising notes (focus session finished)
/// [sessionEnd] = false -> two falling notes  (break finished)
void playChime({bool sessionEnd = true}) {
  try {
    primeAudio();
    final ctx = _ctx;
    if (ctx == null) return;

    final notes = sessionEnd ? [660.0, 880.0, 1320.0] : [880.0, 660.0];
    var t = ctx.currentTime;

    for (final f in notes) {
      final osc = ctx.createOscillator();
      final gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.value = f;

      gain.gain.setValueAtTime(0.0, t);
      gain.gain.linearRampToValueAtTime(0.35, t + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.6);

      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t);
      osc.stop(t + 0.65);
      t += 0.3;
    }
  } catch (_) {
    // Never let a sound problem break the timer.
  }
}