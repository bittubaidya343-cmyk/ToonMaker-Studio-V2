
import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const ToonMakerApp());

class ToonMakerApp extends StatelessWidget {
  const ToonMakerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const HomeScreen(),
    );
  }
}

class FrameData {
  final List<List<Offset>> strokes = [];
  final List<Color> colors = [];
  final List<double> widths = [];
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
        title: const Text('New Project'),
        content: TextField(controller: controller),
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
    if (name != null) setState(() => projects.add(name));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ToonMaker Studio V2')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createProject,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
      body: projects.isEmpty
          ? const Center(child: Text('Create your first project!'))
          : ListView(
              children: projects.map((name) => ListTile(
                title: Text(name),
                leading: const Icon(Icons.movie),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => DrawingEditor(projectName: name),
                  ));
                },
              )).toList(),
            ),
    );
  }
}

class DrawingEditor extends StatefulWidget {
  final String projectName;
  const DrawingEditor({super.key, required this.projectName});

  @override
  State<DrawingEditor> createState() => _DrawingEditorState();
}

class _DrawingEditorState extends State<DrawingEditor> {
  final List<FrameData> frames = [FrameData()];
  int selectedFrame = 0;
  int fps = 12;
  bool playing = false;
  bool loop = true;
  bool eraser = false;
  bool onionSkin = true;
  Color selectedColor = Colors.black;
  double brushSize = 5;
  Timer? timer;

  FrameData get currentFrame => frames[selectedFrame];

  void addFrame() {
    stopAnimation();
    setState(() {
      frames.add(FrameData());
      selectedFrame = frames.length - 1;
    });
  }

  void selectFrame(int index) {
    stopAnimation();
    setState(() => selectedFrame = index);
  }

  void startDrawing(Offset point) {
    if (playing) return;
    setState(() {
      currentFrame.strokes.add([point]);
      currentFrame.colors.add(eraser ? Colors.white : selectedColor);
      currentFrame.widths.add(eraser ? 25 : brushSize);
    });
  }

  void continueDrawing(Offset point) {
    if (playing || currentFrame.strokes.isEmpty) return;
    setState(() => currentFrame.strokes.last.add(point));
  }

  void stopAnimation() {
    timer?.cancel();
    timer = null;
    if (mounted) setState(() => playing = false);
  }

  void togglePlayback() {
    if (playing) {
      stopAnimation();
      return;
    }

    if (frames.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least 2 frames first!')),
      );
      return;
    }

    setState(() => playing = true);

    timer = Timer.periodic(
      Duration(milliseconds: (1000 / fps).round()),
      (t) {
        if (!mounted) {
          t.cancel();
          return;
        }

        if (selectedFrame >= frames.length - 1) {
          if (loop) {
            setState(() => selectedFrame = 0);
          } else {
            stopAnimation();
          }
        } else {
          setState(() => selectedFrame++);
        }
      },
    );
  }

  void undo() {
    if (currentFrame.strokes.isEmpty) return;
    setState(() {
      currentFrame.strokes.removeLast();
      currentFrame.colors.removeLast();
      currentFrame.widths.removeLast();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projectName),
        actions: [
          IconButton(onPressed: undo, icon: const Icon(Icons.undo)),
          IconButton(
            onPressed: () => setState(() {
              currentFrame.strokes.clear();
              currentFrame.colors.clear();
              currentFrame.widths.clear();
            }),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF222336),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  onPressed: () => setState(() => eraser = false),
                  color: !eraser ? Colors.purpleAccent : Colors.white,
                  icon: const Icon(Icons.brush),
                ),
                IconButton(
                  onPressed: () => setState(() => eraser = true),
                  color: eraser ? Colors.purpleAccent : Colors.white,
                  icon: const Icon(Icons.auto_fix_normal),
                ),
                IconButton(
                  onPressed: () => setState(() => selectedColor = Colors.black),
                  icon: const Icon(Icons.circle, color: Colors.white),
                ),
                IconButton(
                  onPressed: () => setState(() => selectedColor = Colors.red),
                  icon: const Icon(Icons.circle, color: Colors.red),
                ),
                IconButton(
                  onPressed: () => setState(() => selectedColor = Colors.blue),
                  icon: const Icon(Icons.circle, color: Colors.blue),
                ),
                IconButton(
                  onPressed: () => setState(() => selectedColor = Colors.green),
                  icon: const Icon(Icons.circle, color: Colors.green),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              color: Colors.white,
              child: GestureDetector(
                onPanStart: (d) => startDrawing(d.localPosition),
                onPanUpdate: (d) => continueDrawing(d.localPosition),
                child: CustomPaint(
                  painter: DrawingPainter(
                    currentFrame,
                    selectedFrame > 0 && onionSkin && !playing
                        ? frames[selectedFrame - 1]
                        : null,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            color: const Color(0xFF191A27),
            child: Row(
              children: [
                IconButton(
                  onPressed: togglePlayback,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  color: Colors.purpleAccent,
                  iconSize: 32,
                ),
                const Text('FPS'),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: fps,
                  items: [6, 12, 24, 30].map((v) =>
                    DropdownMenuItem(value: v, child: Text('$v'))
                  ).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => fps = v);
                      if (playing) {
                        stopAnimation();
                        togglePlayback();
                      }
                    }
                  },
                ),
                const Spacer(),
                const Text('Loop'),
                Switch(
                  value: loop,
                  onChanged: (v) => setState(() => loop = v),
                ),
                IconButton(
                  onPressed: () => setState(() => onionSkin = !onionSkin),
                  color: onionSkin ? Colors.purpleAccent : Colors.white,
                  icon: const Icon(Icons.layers),
                ),
                IconButton(
                  onPressed: addFrame,
                  icon: const Icon(Icons.add_circle),
                  color: Colors.purpleAccent,
                ),
              ],
            ),
          ),
          Container(
            height: 85,
            color: const Color(0xFF222336),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: frames.length,
              itemBuilder: (context, index) {
                final selected = index == selectedFrame;
                return GestureDetector(
                  onTap: () => selectFrame(index),
                  child: Container(
                    width: 65,
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF514080)
                          : const Color(0xFF303044),
                      border: Border.all(
                        color: selected ? Colors.purpleAccent : Colors.white24,
                        width: selected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.image),
                        const SizedBox(height: 5),
                        Text('Frame ${index + 1}'),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DrawingPainter extends CustomPainter {
  final FrameData current;
  final FrameData? previous;

  DrawingPainter(this.current, this.previous);

  void drawStrokes(Canvas canvas, FrameData frame, bool faint) {
    for (int i = 0; i < frame.strokes.length; i++) {
      final color = faint
          ? Colors.red.withValues(alpha: 0.25)
          : frame.colors[i];

      final paint = Paint()
        ..color = color
        ..strokeWidth = frame.widths[i]
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final points = frame.strokes[i];
      if (points.isEmpty) continue;

      if (points.length == 1) {
        canvas.drawCircle(
          points.first,
          frame.widths[i] / 2,
          Paint()..color = color,
        );
      } else {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (previous != null) drawStrokes(canvas, previous!, true);
    drawStrokes(canvas, current, false);
  }

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}
