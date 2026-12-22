import 'package:material_ui/material_ui.dart';

import 'src/screens/lobby_screen.dart';
import 'src/theme.dart';

void main() {
  runApp(const SeasonsApp());
}

class SeasonsApp extends StatelessWidget {
  const SeasonsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Seasons: Farm to Market',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const LobbyScreen(),
    );
  }
}
