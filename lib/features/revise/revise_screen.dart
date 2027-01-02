import 'package:flutter/widgets.dart';

import '../../ui/shell/shell.dart';
import 'revise_session.dart';
import 'session_plan.dart';
import 'session_view.dart';
import 'start_view.dart';
import 'summary_view.dart';

/// Revise: collected words as flashcards. One screen with three states:
/// the start, a running session, and its summary.
class ReviseScreen extends StatefulWidget {
  const ReviseScreen({super.key});

  @override
  State<ReviseScreen> createState() => _ReviseScreenState();
}

class _ReviseScreenState extends State<ReviseScreen> {
  ReviseSession? _session;

  /// The length asked for, for "Another round".
  int _limit = 0;

  void _start(int limit) {
    final session = ReviseSession(AppScope.of(context).store, limit: limit)
      ..addListener(_onSession);
    _leave();
    if (session.isFinished) {
      session.dispose(); // the words were gone by the time of the tap
      setState(() {});
      return;
    }
    AppNav.of(context).setChromeHidden(true);
    setState(() {
      _session = session;
      _limit = limit;
    });
  }

  void _onSession() {
    final session = _session!;
    if (session.isFinished && !session.hasSummary) {
      _done();
    } else {
      setState(() {});
    }
  }

  void _done() {
    AppNav.of(context).setChromeHidden(false);
    setState(_leave);
  }

  /// Lets go of the session once the widgets that listen to it are gone.
  void _leave() {
    final session = _session;
    _session = null;
    if (session == null) return;
    session.removeListener(_onSession);
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
  }

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return StartView(onStart: _start);
    if (!session.isFinished) return SessionView(session, key: ObjectKey(session));
    final more = session.store.dueCount > 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _done();
      },
      child: SummaryView(
        summary: session.summary,
        onAnotherRound: more ? () => _start(_limit) : null,
        onDone: _done,
        next: more ? null : SessionPlan.of(session.store).next,
      ),
    );
  }
}
