import 'dart:js_interop';

// These call the small helper defined in web/index.html (window.focusTicker).
// It runs the 1-second tick inside a Web Worker, because browsers slow normal
// timers in background tabs (after ~5 min to once per minute), which would
// make the end-of-session sound and the tab timer late.

@JS('focusTicker.start')
external void _start(JSFunction onTick);

@JS('focusTicker.stop')
external void _stop();

/// Starts a 1-second ticker. Throws if the helper is missing from index.html
/// (the caller falls back to a normal Dart Timer in that case).
void startWorkerTicker(void Function() onTick) {
  _start(onTick.toJS);
}

void stopWorkerTicker() => _stop();