
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ToonMakerApp());
}

const purple = Color(0xFF8B5CF6);

class ToonMakerApp extends StatelessWidget {
  const ToonMakerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ToonMaker Studio V2',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: purple,
        scaffoldBackgroundColor: const Color(0xFF15151F),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// ---------------- PROJECT STORAGE ----------------

class ProjectStore {
  static Future<Directory> folder() async {
    final dir = await getApplicationDocumentsDirectory();
    final projectDir = Directory('${dir.path}/ToonMakerProjects');
    if (!await projectDir.exists()) {
      await projectDir.create(recursive: true);
    }
    return projectDir;
  }

  static Future<List<File>> getProjects() async {
    final dir = await folder();
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
  }

  static Future<File> createFile(String name) async {
    final dir = await folder();
    final id = DateTime.now().microsecondsSinceEpoch;
    return File('${dir.path}/project_$id.json');
  }
}

// ---------------- DRAWING DATA ----------------

class DrawStroke {
  List<Offset> points;
  int color;
  double width;
  bool erase;

  DrawStroke({
    required this.points,
    required this.color,
    required this.width,
    this.erase = false,
  });

  Map<String, dynamic> toJson() => {
        'points': points.map((p) => [p.dx, p.dy]).toList(),
        'color': color,
        'width': width,
        'erase': erase,
      };

  factory DrawStroke.fromJson(Map<String, dynamic> json) {
    return DrawStroke(
      points: (json['points'] as List)
          .map((p) => Offset(
                (p[0] as num).toDouble(),
                (p[1] as num).toDouble(),
              ))
          .toList(),
      color: json['color'] as int,
      width: (json['width'] as num).toDouble(),
      erase: json['erase'] == true,
    );
  }
}

class FrameData {
  List<DrawStroke> strokes;

  FrameData({List<DrawStroke>? strokes})
      : strokes = strokes ?? [];

  Map<String, dynamic> toJson() => {
        'strokes': strokes.map((s) => s.toJson()).toList(),
      };

  factory FrameData.fromJson(Map<String, dynamic> json) {
    return FrameData(
      strokes: (json['strokes'] as List)
          .map((s) => DrawStroke.fromJson(
                Map<String, dynamic>.from(s),
              ))
          .toList(),
    );
  }
}

class AnimationProject {
  String name;
  List<FrameData> frames;
  int fps;
  bool loop;

  AnimationProject({
    required this.name,
    List<FrameData>? frames,
    this.fps = 12,
    this.loop = true,
  }) : frames = frames ?? [FrameData()];

  Map<String, dynamic> toJson() => {
        'name': name,
        'fps': fps,
        'loop': loop,
        'frames': frames.map((f) => f.toJson()).toList(),
      };

  factory AnimationProject.fromJson(Map<String, dynamic> json) {
    return AnimationProject(
      name: json['name'] ?? 'My Project',
      fps: json['fps'] ?? 12,
      loop: json['loop'] ?? true,
      frames: (json['frames'] as List)
          .map((f) => FrameData.fromJson(
                Map<String, dynamic>.from(f),
              ))
          .toList(),
    );
  }
}

// ---------------- HOME SCREEN ----------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<File> files = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadProjects();
  }

  Future<void> loadProjects() async {
    final result = await ProjectStore.getProjects();
    if (!mounted) return;
    setState(() {
      files = result.reversed.toList();
      loading = false;
    });
  }

  Future<void> createProject() async {
    final controller = TextEditingController();

    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Project'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Project name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (name == null || name.trim().isEmpty) return;

    final project = AnimationProject(name: name.trim());
    final file = await ProjectStore.createFile(name);
    await file.writeAsString(jsonEncode(project.toJson()));

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DrawingEditor(
          project: project,
          file: file,
        ),
      ),
    );
    loadProjects();
  }

  Future<void> openProject(File file) async {
    try {
      final data = jsonDecode(await file.readAsString());
      final project = AnimationProject.fromJson(
        Map<String, dynamic>.from(data),
      );

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DrawingEditor(
            project: project,
            file: file,
          ),
        ),
      );
      loadProjects();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Project খুলতে সমস্যা হয়েছে')),
      );
    }
  }

  Future<void> deleteProject(File file) async {
    await file.delete();
    loadProjects();
  }

  Future<String> projectName(File file) async {
    try {
      final data = jsonDecode(await file.readAsString());
      return data['name'] ?? 'My Project';
    } catch (_) {
      return 'My Project';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ToonMaker Studio V2'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createProject,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : files.isEmpty
              ? const Center(
                  child: Text(
                    'এখনও কোনো project সেভ করা হয়নি।',
                    style: TextStyle(fontSize: 16),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: files.length,
                  itemBuilder: (context, index) {
                    final file = files[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.movie_creation_outlined,
                          color: purple,
                        ),
                        title: FutureBuilder<String>(
                          future: projectName(file),
                          builder: (context, snapshot) =>
                              Text(snapshot.data ?? 'Loading...'),
                        ),
                        subtitle: const Text('Saved on this phone'),
                        onTap: () => openProject(file),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => deleteProject(file),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

// ---------------- DRAWING EDITOR ----------------

class DrawingEditor extends StatefulWidget {
  final AnimationProject project;
  final File file;

  const DrawingEditor({
    super.key,
    required this.project,
    required this.file,
  });

  @override
  State<DrawingEditor> createState() => _DrawingEditorState();
}

class _DrawingEditorState extends State<DrawingEditor> {
  int selectedFrame = 0;
  int selectedColor = 0xFF000000;
  double brushSize = 4;
  bool eraser = false;
  bool onionSkin = false;
  bool playing = false;
  Timer? timer;
  DrawStroke? currentStroke;

  FrameData get current => widget.project.frames[selectedFrame];

  Future<void> saveProject() async {
    try {
      await widget.file.writeAsString(
        jsonEncode(widget.project.toJson()),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Project Saved Successfully'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save করা যায়নি')),
      );
    }
  }

  void addFrame() {
    setState(() {
      widget.project.frames.add(FrameData());
      selectedFrame = widget.project.frames.length - 1;
    });
    saveProject();
  }

  void undo() {
    if (current.strokes.isEmpty) return;
    setState(() => current.strokes.removeLast());
    saveProject();
  }

  void clearFrame() {
    setState(() => current.strokes.clear());
    saveProject();
  }

  void startPlayback() {
    if (playing) {
      timer?.cancel();
      setState(() => playing = false);
      return;
    }

    setState(() => playing = true);
    timer?.cancel();

    timer = Timer.periodic(
      Duration(milliseconds: (1000 / widget.project.fps).round()),
      (_) {
        if (!mounted) return;

        if (selectedFrame < widget.project.frames.length - 1) {
          setState(() => selectedFrame++);
        } else if (widget.project.loop) {
          setState(() => selectedFrame = 0);
        } else {
          timer?.cancel();
          setState(() => playing = false);
        }
      },
    );
  }

  void stopPlayback() {
    timer?.cancel();
    if (playing && mounted) {
      setState(() => playing = false);
    }
  }

  void addPoint(Offset position, Size size) {
    final point = Offset(
      (position.dx / size.width).clamp(0.0, 1.0),
      (position.dy / size.height).clamp(0.0, 1.0),
    );

    setState(() {
      if (currentStroke == null) {
        currentStroke = DrawStroke(
          points: [point],
          color: selectedColor,
          width: brushSize,
          erase: eraser,
        );
        current.strokes.add(currentStroke!);
      } else {
        currentStroke!.points.add(point);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.file.writeAsString(
      jsonEncode(widget.project.toJson()),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          IconButton(
            tooltip: 'Save Project',
            onPressed: saveProject,
            icon: const Icon(Icons.save),
          ),
        ],
      ),
      body: Column(
        children: [
          // Drawing tools
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Brush',
                  onPressed: () => setState(() => eraser = false),
                  icon: Icon(
                    Icons.brush,
                    color: !eraser ? purple : null,
                  ),
                ),
                IconButton(
                  tooltip: 'Eraser',
                  onPressed: () => setState(() => eraser = true),
                  icon: Icon(
                    Icons.auto_fix_high,
                    color: eraser ? purple : null,
                  ),
                ),
                colorButton(Colors.black),
                colorButton(Colors.red),
                colorButton(Colors.blue),
                colorButton(Colors.green),
                IconButton(
                  tooltip: 'Undo',
                  onPressed: undo,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Clear Frame',
                  onPressed: clearFrame,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),

          // Brush size
          Row(
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 12),
                child: Text('Brush Size'),
              ),
              Expanded(
                child: Slider(
                  value: brushSize,
                  min: 1,
                  max: 20,
                  onChanged: (v) => setState(() => brushSize = v),
                ),
              ),
              Text(brushSize.toStringAsFixed(0)),
              const SizedBox(width: 12),
            ],
          ),

          // Drawing canvas
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasSize = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );

                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: purple, width: 1.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: GestureDetector(
                      onPanStart: (details) {
                        stopPlayback();
                        currentStroke = null;
                        addPoint(details.localPosition, canvasSize);
                      },
                      onPanUpdate: (details) {
                        addPoint(details.localPosition, canvasSize);
                      },
                      onPanEnd: (_) {
                        currentStroke = null;
                        saveProject();
                      },
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: DrawingPainter(
                          strokes: current.strokes,
                          previousStrokes: onionSkin && selectedFrame > 0
                              ? widget.project
                                  .frames[selectedFrame - 1].strokes
                              : [],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Playback controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: startPlayback,
                icon: Icon(
                  playing ? Icons.pause_circle : Icons.play_circle,
                  size: 38,
                  color: purple,
                ),
              ),
              const SizedBox(width: 8),
              const Text('FPS'),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: widget.project.fps,
                items: [6, 12, 24, 30]
                    .map((v) => DropdownMenuItem(
                          value: v,
                          child: Text('$v'),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => widget.project.fps = v);
                  if (playing) {
                    stopPlayback();
                    startPlayback();
                  }
                  saveProject();
                },
              ),
              const SizedBox(width: 12),
              const Text('Loop'),
              Switch(
                value: widget.project.loop,
                onChanged: (v) {
                  setState(() => widget.project.loop = v);
                  saveProject();
                },
              ),
              const Text('Onion'),
              Switch(
                value: onionSkin,
                onChanged: (v) => setState(() => onionSkin = v),
              ),
            ],
          ),

          // Timeline
          Container(
            height: 85,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: addFrame,
                  icon: const Icon(
                    Icons.add_box,
                    color: purple,
                    size: 30,
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.project.frames.length,
                    itemBuilder: (context, index) {
                      final selected = selectedFrame == index;
                      return GestureDetector(
                        onTap: () {
                          stopPlayback();
                          setState(() => selectedFrame = index);
                        },
                        child: Container(
                          width: 65,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: selected
                                ? purple.withOpacity(0.35)
                                : const Color(0xFF292938),
                            border: Border.all(
                              color: selected ? purple : Colors.white24,
                              width: selected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.image_outlined),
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
          ),
        ],
      ),
    );
  }

  Widget colorButton(Color color) {
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedColor = color.toARGB32();
          eraser = false;
        });
      },
      child: Container(
        width: 27,
        height: 27,
        margin: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selectedColor == color.toARGB32()
                ? purple
                : Colors.white54,
            width: selectedColor == color.toARGB32() ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

// ---------------- CANVAS PAINTER ----------------

class DrawingPainter extends CustomPainter {
  final List<DrawStroke> strokes;
  final List<DrawStroke> previousStrokes;

  DrawingPainter({
    required this.strokes,
    required this.previousStrokes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = Colors.white;
    canvas.drawRect(Offset.zero & size, background);

    void drawStrokes(List<DrawStroke> list, {bool faint = false}) {
      for (final stroke in list) {
        if (stroke.points.isEmpty) continue;

        final paint = Paint()
          ..color = faint
              ? Colors.red.withOpacity(0.22)
              : Color(stroke.color)
          ..strokeWidth = stroke.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke
          ..blendMode = stroke.erase && !faint
              ? BlendMode.clear
              : BlendMode.srcOver;

        if (stroke.points.length == 1) {
          final p = Offset(
            stroke.points.first.dx * size.width,
            stroke.points.first.dy * size.height,
          );
          canvas.drawCircle(
            p,
            stroke.width / 2,
            paint..style = PaintingStyle.fill,
          );
        } else {
          final path = ui.Path();
          final first = stroke.points.first;
          path.moveTo(
            first.dx * size.width,
            first.dy * size.height,
          );

          for (final point in stroke.points.skip(1)) {
            path.lineTo(
              point.dx * size.width,
              point.dy * size.height,
            );
          }
          canvas.drawPath(path, paint);
        }
      }
    }

    drawStrokes(previousStrokes, faint: true);
    drawStrokes(strokes);
  }

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}
