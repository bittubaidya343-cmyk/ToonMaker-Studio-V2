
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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> projects = [];

  Future<void> createProject() async {
    final controller = TextEditingController();

    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create New Project'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter project name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (name != null) {
      setState(() => projects.add(name));
    }
  }

  void openProject(String name) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DrawingEditor(projectName: name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ToonMaker Studio V2'),
        backgroundColor: const Color(0xFF191A27),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createProject,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
      body: projects.isEmpty
          ? const Center(
              child: Text('Create your first project!'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: projects.length,
              itemBuilder: (context, index) {
                return Card(
                  color: const Color(0xFF222336),
                  child: ListTile(
                    leading: const Icon(
                      Icons.movie,
                      color: Color(0xFF9B7BFF),
                    ),
                    title: Text(projects[index]),
                    subtitle: const Text('Animation Project'),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: () => openProject(projects[index]),
                  ),
                );
              },
            ),
    );
  }
}

class DrawingEditor extends StatefulWidget {
  final String projectName;

  const DrawingEditor({
    super.key,
    required this.projectName,
  });

  @override
  State<DrawingEditor> createState() => _DrawingEditorState();
}

class _DrawingEditorState extends State<DrawingEditor> {
  final List<List<Offset>> strokes = [];
  final List<Color> strokeColors = [];
  final List<double> strokeWidths = [];

  Color selectedColor = Colors.black;
  double brushSize = 5;
  bool eraser = false;

  void startDrawing(Offset point) {
    setState(() {
      strokes.add([point]);
      strokeColors.add(eraser ? Colors.white : selectedColor);
      strokeWidths.add(eraser ? 25 : brushSize);
    });
  }

  void continueDrawing(Offset point) {
    if (strokes.isEmpty) return;
    setState(() {
      strokes.last.add(point);
    });
  }

  void undo() {
    if (strokes.isEmpty) return;
    setState(() {
      strokes.removeLast();
      strokeColors.removeLast();
      strokeWidths.removeLast();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projectName),
        backgroundColor: const Color(0xFF191A27),
        actions: [
          IconButton(
            onPressed: undo,
            icon: const Icon(Icons.undo),
            tooltip: 'Undo',
          ),
          IconButton(
            onPressed: () {
              setState(() {
                strokes.clear();
                strokeColors.clear();
                strokeWidths.clear();
              });
            },
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFF222336),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  onPressed: () => setState(() => eraser = false),
                  color: !eraser ? Colors.purpleAccent : Colors.white,
                  icon: const Icon(Icons.brush),
                  tooltip: 'Brush',
                ),
                IconButton(
                  onPressed: () => setState(() => eraser = true),
                  color: eraser ? Colors.purpleAccent : Colors.white,
                  icon: const Icon(Icons.auto_fix_normal),
                  tooltip: 'Eraser',
                ),
                IconButton(
                  onPressed: () => setState(
                    () => selectedColor = Colors.black,
                  ),
                  color: Colors.white,
                  icon: const Icon(Icons.circle, color: Colors.black),
                ),
                IconButton(
                  onPressed: () => setState(
                    () => selectedColor = Colors.red,
                  ),
                  icon: const Icon(Icons.circle, color: Colors.red),
                ),
                IconButton(
                  onPressed: () => setState(
                    () => selectedColor = Colors.blue,
                  ),
                  icon: const Icon(Icons.circle, color: Colors.blue),
                ),
                IconButton(
                  onPressed: () => setState(
                    () => selectedColor = Colors.green,
                  ),
                  icon: const Icon(Icons.circle, color: Colors.green),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text('Brush Size'),
                Expanded(
                  child: Slider(
                    value: brushSize,
                    min: 1,
                    max: 20,
                    onChanged: (value) {
                      setState(() => brushSize = value);
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              color: Colors.white,
              child: GestureDetector(
                onPanStart: (details) {
                  startDrawing(details.localPosition);
                },
                onPanUpdate: (details) {
                  continueDrawing(details.localPosition);
                },
                child: CustomPaint(
                  painter: DrawingPainter(
                    strokes,
                    strokeColors,
                    strokeWidths,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Container(
            height: 55,
            color: const Color(0xFF222336),
            child: const Center(
              child: Text('Frame 1  |  Drawing Canvas'),
            ),
          ),
        ],
      ),
    );
  }
}

class DrawingPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final List<Color> colors;
  final List<double> widths;

  DrawingPainter(this.strokes, this.colors, this.widths);

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < strokes.length; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..strokeWidth = widths[i]
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final points = strokes[i];

      if (points.length == 1) {
        canvas.drawCircle(
          points.first,
          widths[i] / 2,
          Paint()..color = colors[i],
        );
      } else {
        final path = Path()..moveTo(
          points.first.dx,
          points.first.dy,
        );

        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }

        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}
