import 'package:flutter_test/flutter_test.dart';
import 'package:ruliad_app/ui/span.dart';

void main() {
  test('window spans match the Grok client', () {
    expect(ruliadSpan(393), RuliadSpan.stack);
    expect(ruliadSpan(679), RuliadSpan.stack);
    expect(ruliadSpan(680), RuliadSpan.rail);
    expect(ruliadSpan(834), RuliadSpan.rail);
    expect(ruliadSpan(959), RuliadSpan.rail);
    expect(ruliadSpan(960), RuliadSpan.split);
    expect(ruliadSpan(1032), RuliadSpan.split);
    expect(ruliadSpan(1179), RuliadSpan.split);
    expect(ruliadSpan(1180), RuliadSpan.desk);
    expect(ruliadSpan(1194), RuliadSpan.desk);
    expect(ruliadSpan(1376), RuliadSpan.desk);
  });
}
