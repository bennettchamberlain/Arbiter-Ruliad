/// How many columns the window gets, following the Grok client.
///
/// A phone is one column. A narrow iPad is an icon rail and the thread.
/// A wider window adds the conversation list. The widest adds the side panel.
enum RuliadSpan { stack, rail, split, desk }

/// Phone, including a large phone in landscape.
const ruliadStackMax = 680.0;

/// iPad portrait and a squeezed desktop window. Icon rail and thread.
const ruliadRailMax = 960.0;

/// iPad landscape and a medium window. List and thread.
const ruliadSplitMax = 1180.0;

RuliadSpan ruliadSpan(double width) {
  if (width < ruliadStackMax) return RuliadSpan.stack;
  if (width < ruliadRailMax) return RuliadSpan.rail;
  if (width < ruliadSplitMax) return RuliadSpan.split;
  return RuliadSpan.desk;
}
