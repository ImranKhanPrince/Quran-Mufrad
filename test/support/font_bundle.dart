import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The app's assets, where the files of the Madinah font wait for [release].
class FontBundle extends CachingAssetBundle {
  /// The files of that font that were asked for.
  final List<String> asked = [];
  final Completer<void> _gate = Completer();
  bool _broken = false;

  /// Lets the files through, or with [broken] makes them unreadable. Can be
  /// called again to change that.
  void release({bool broken = false}) {
    _broken = broken;
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('madinah.json') || key.contains('UthmanicHafs')) {
      asked.add(key);
      await _gate.future;
      if (_broken) throw FlutterError('no $key');
    }
    return rootBundle.load(key);
  }
}
