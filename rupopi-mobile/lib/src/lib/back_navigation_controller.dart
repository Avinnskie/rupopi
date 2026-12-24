/// Allows the currently active screen inside `AppShell` to consume a hardware
/// or gesture Back press (e.g. closing inline search, stepping back a sub-tab,
/// or returning from receipt review to live camera) before `AppShell` pops its
/// main tab history.
class BackInterceptController {
  bool Function()? _handler;

  void attach(bool Function() handler) {
    _handler = handler;
  }

  void detach(bool Function() handler) {
    if (_handler == handler) {
      _handler = null;
    }
  }

  bool handleBack() => _handler?.call() ?? false;
}
