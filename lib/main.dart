import 'package:flutter/material.dart';

void main() {
  runApp(const ToonMakerApp());
}

class ToonMakerApp extends StatelessWidget {
  const ToonMakerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ToonMaker Studio V2',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF10111A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF9B7BFF),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ToonMaker Studio V2'),
        backgroundColor: const Color(0xFF191A27),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.movie_creation,
              size: 90,
              color: Color(0xFF9B7BFF),
            ),
            const SizedBox(height: 20),
            const Text(
              'Welcome to ToonMaker Studio!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Create Your Own 2D Animation',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 35),
            ElevatedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.add),
              label: const Text('New Project'),
            ),
          ],
        ),
      ),
    );
  }
}
