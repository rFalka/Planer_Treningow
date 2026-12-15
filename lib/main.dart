import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const PlannerApp());
}

class PlannerApp extends StatelessWidget {
  const PlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Planer Treningów',
      home: Scaffold(body: Center(child: Text('Planer Treningów'))),
    );
  }
}
