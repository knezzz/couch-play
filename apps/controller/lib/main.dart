import 'dart:js_interop';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'app.dart';
import 'connection.dart';
import 'pack_upload.dart';
import 'screens/blef_field.dart';
import 'theme.dart';

String _token() {
  const key = 'couchplay.token';
  var t = web.window.localStorage.getItem(key);
  if (t == null) {
    final r = Random.secure();
    t = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
    web.window.localStorage.setItem(key, t);
  }
  return t;
}

const _nameKey = 'couchplay.name', _charKey = 'couchplay.character';

SavedJoin? _saved() {
  final n = web.window.localStorage.getItem(_nameKey);
  if (n == null || n.isEmpty) return null;
  return SavedJoin(n, web.window.localStorage.getItem(_charKey) ?? '');
}

void _save(SavedJoin? j) {
  if (j == null) {
    web.window.localStorage.removeItem(_nameKey);
    web.window.localStorage.removeItem(_charKey);
  } else {
    web.window.localStorage.setItem(_nameKey, j.name);
    web.window.localStorage.setItem(_charKey, j.character);
  }
}

// Chrome refuses quietly until the page was tapped once (joining counts).
void _vibrate(List<int> pattern) =>
    web.window.navigator.vibrate([for (final ms in pattern) ms.toJS].toJS);

void main() {
  if (Uri.base.queryParameters['spike'] == 'blef') {
    runApp(MaterialApp(theme: theme, home: const BlefSpikeScreen()));
    return;
  }
  final loc = Uri.parse(web.window.location.href);
  final ws = Uri(
    scheme: loc.scheme == 'https' ? 'wss' : 'ws',
    host: loc.host,
    port: loc.port,
    path: '/ws',
  );
  runApp(
    App(
      Connection(ws, _token()),
      addPack: pickAndUploadPack,
      saved: _saved(),
      onSave: _save,
      vibrate: _vibrate,
    ),
  );
}
