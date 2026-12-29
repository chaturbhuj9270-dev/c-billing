import 'dart:async';

import 'package:flutter/material.dart';
import 'shell_backdrop.dart';

/// Opens [child] once the shop's GST, unit and product settings are loaded.
///
/// After sign-in the dashboard opens before these settings have arrived. Pages
/// that calculate with them wait here, so a bill never starts with the wrong
/// tax setting. With settings already loaded [child] shows at once.
class OwnerSettingsGate extends StatefulWidget {
  const OwnerSettingsGate({super.key, required this.child});

  final Widget child;

  static Future<void>? _loading;

  /// [settings] must end by itself, also without internet.
  static void waitFor(Future<void> settings) {
    late final Future<void> loading;
    loading = settings.catchError((Object _) {}).whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    _loading = loading;
  }

  @override
  State<OwnerSettingsGate> createState() => _OwnerSettingsGateState();
}

class _OwnerSettingsGateState extends State<OwnerSettingsGate> {
  bool _ready = OwnerSettingsGate._loading == null;

  @override
  void initState() {
    super.initState();
    OwnerSettingsGate._loading?.then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => _ready
      ? widget.child
      : Material(
          color: ShellBackdrop.page(context),
          child: const Center(child: CircularProgressIndicator()),
        );
}
