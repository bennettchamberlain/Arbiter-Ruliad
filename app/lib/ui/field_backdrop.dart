import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ruliad_app/ui/field_mount.dart'
    if (dart.library.ui_web) 'package:ruliad_app/ui/field_mount_web.dart';
import 'package:ruliad_app/ui/glass.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The mark, behind [child], pinned to the bottom of the window.
///
/// The layer is a sibling of the page, not a child of its scroll view, and it
/// is one viewport tall measured from the bottom edge. Settings and the
/// sign-in form can scroll without carrying the shader away.
class FieldLayer extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final on = watchField(context);
    final height = MediaQuery.sizeOf(context).height;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (on)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: height,
            child: const IgnorePointer(
              child: FieldBackdrop(key: Key('field-backdrop')),
            ),
          ),
        child,
      ],
    );
  }
}

/// The logo shader, full bleed, behind the glass. Pointers pass through.
class FieldBackdrop extends StatefulWidget {
  const new({super.key});

  @override
  State<FieldBackdrop> createState() => _FieldBackdropState();
}

class _FieldBackdropState extends State<FieldBackdrop> {
  WebViewController? _controller;
  var _hosted = false;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  @override
  void dispose() {
    if (_hosted) releaseFieldDocument();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      final html = await rootBundle.loadString('assets/field/index.html');
      const query = '?bg=1&speed=0.35&relief=0.72&grain=1.2&mud=0.18&yaw=0.03';
      final patched = html.replaceFirst(
        'const params = new URLSearchParams(location.search);',
        'const params = new URLSearchParams(location.search.length > 1 '
            '? location.search : "$query");',
      );
      final hosted = mountFieldDocument(patched);
      if (hosted) {
        if (!mounted) {
          releaseFieldDocument();
          return;
        }
        setState(() => _hosted = true);
        return;
      }
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setBackgroundColor(bone);
      await controller.loadHtmlString(patched, baseUrl: 'https://ruliad.field');
      if (!mounted) return;
      setState(() => _controller = controller);
    } on Object {
      // No web view on this platform (widget tests, linux). The bone fill
      // stays; the page above it is unchanged.
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller != null) return WebViewWidget(controller: controller);
    // The web host draws the shader in a fixed frame behind this view.
    // An opaque plate here would hide it.
    if (_hosted) return const SizedBox.expand();
    return const ColoredBox(color: bone);
  }
}
