import 'dart:async';

import 'package:web/web.dart' as web;

const _id = 'ruliad-field-backdrop';
const _blendId = 'ruliad-field-blend';

/// CanvasKit paints an opaque scene, so a frame behind the view never shows.
/// Multiply lets the bone glass reveal the shader without covering the type.
const _blendCss =
    'canvas, flt-scene, flt-scene-host, flt-canvas-container, flt-glass-pane '
    '{ mix-blend-mode: multiply !important; }';

var _epoch = 0;

/// Pins the shader to the browser viewport, behind the Flutter view.
///
/// A platform view inside the widget tree scrolls with the document. This
/// frame is `position: fixed` on the page itself, anchored to the bottom, so
/// settings content can scroll without taking the mark with it.
bool mountFieldDocument(String html) {
  final body = web.document.body;
  if (body == null || html.isEmpty) return false;

  releaseFieldDocument();
  final frame = web.HTMLIFrameElement()
    ..id = _id
    ..setAttribute('srcdoc', html)
    ..setAttribute('aria-hidden', 'true')
    ..setAttribute('title', '');
  frame.style
    ..setProperty('position', 'fixed')
    ..setProperty('left', '0')
    ..setProperty('right', '0')
    ..setProperty('bottom', '0')
    ..setProperty('width', '100%')
    ..setProperty('height', '100dvh')
    ..setProperty('border', '0')
    ..setProperty('z-index', '0')
    ..setProperty('pointer-events', 'none');
  body.insertBefore(frame, body.firstChild);
  _showFieldThroughGlass(_epoch);
  return true;
}

void releaseFieldDocument() {
  _epoch++;
  web.document.getElementById(_id)?.remove();
  web.document.getElementById(_blendId)?.remove();
  web.document
      .querySelector('flt-glass-pane')
      ?.shadowRoot
      ?.getElementById(_blendId)
      ?.remove();
}

void _showFieldThroughGlass(int epoch, [int attempt = 0]) {
  if (epoch != _epoch) return;
  final root = web.document.querySelector('flt-glass-pane')?.shadowRoot;
  if (root == null) {
    if (attempt >= 60) return;
    Timer(
      const Duration(milliseconds: 50),
      () => _showFieldThroughGlass(epoch, attempt + 1),
    );
    return;
  }
  final head = web.document.head;
  if (head != null && head.querySelector('#$_blendId') == null) {
    head.appendChild(_blendStyle());
  }
  if (root.getElementById(_blendId) == null) {
    root.appendChild(_blendStyle());
  }
}

web.HTMLStyleElement _blendStyle() {
  return web.HTMLStyleElement()
    ..id = _blendId
    ..textContent = _blendCss;
}
