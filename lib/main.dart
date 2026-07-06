import 'package:flutter/material.dart';
import 'home_page.dart';

void main() => runApp(const Bass8DApp());

class Bass8DApp extends StatelessWidget {
  const Bass8DApp({super.key});

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF8A5BFF); // electric violet
    const bg = Color(0xFF0B0B12);
    const surface = Color(0xFF16161F);

    return MaterialApp(
      title: 'Bass 8D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: Color(0xFF18FFE0),
          surface: surface,
          background: bg,
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: accent,
          thumbColor: accent,
          inactiveTrackColor: Color(0xFF2A2A38),
        ),
        fontFamily: 'Roboto',
      ),
      home: const HomePage(),
    );
  }
}
