import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruliad_app/chat/parts/chat_part.dart';
import 'package:ruliad_app/graph/ontology_view.dart';

import '../helpers/pump_app.dart';

void main() {
  testWidgets('selecting the busiest term shows what it means', (tester) async {
    const graph = ChatGraph(
      nodes: [
        ChatGraphNode(name: 'Ruliad', kind: 'project', subtitle: 'world substrate'),
        ChatGraphNode(name: 'ship chat', kind: 'goal', subtitle: 'the phone'),
      ],
      edges: [
        ChatGraphLink(
          source: 'Ruliad',
          target: 'ship chat',
          kind: 'pursues',
          status: 'verified',
        ),
      ],
    );

    await tester.pumpApp(
      const SizedBox(
        width: 400,
        height: 420,
        child: OntologyCanvas(graph: graph, fill: true),
      ),
    );

    expect(find.text('Ruliad'), findsOneWidget);
    expect(find.text('world substrate'), findsOneWidget);
    expect(find.text('Ruliad pursues ship chat'), findsOneWidget);
  });

  testWidgets('an empty graph says so', (tester) async {
    await tester.pumpApp(const OntologyCanvas(graph: ChatGraph()));
    expect(find.text('Nothing stored yet.'), findsOneWidget);
  });
}
