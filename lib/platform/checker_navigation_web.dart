import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get canReturnToChecker =>
    (Uri.base.path == '/makchagak' ||
        Uri.base.path.startsWith('/makchagak/')) &&
    Uri.base.queryParameters['embedded'] != '1';

void returnToChecker() {
  final parent = web.window.parent;
  if (parent != null && parent != web.window) {
    parent.postMessage(
      'makchagak:return-to-checker'.toJS,
      Uri.base.origin.toJS,
    );
  } else {
    web.window.location.assign('/');
  }
}

bool get isEmbeddedChecker => Uri.base.queryParameters['embedded'] == '1';

void notifyCheckerReady() {
  web.document.documentElement?.setAttribute('data-makchagak-ready', 'true');
  if (isEmbeddedChecker) {
    web.window.parent?.postMessage(
      'makchagak:ready'.toJS,
      Uri.base.origin.toJS,
    );
  }
}
