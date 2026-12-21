
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

const purple = Color(0xFF7952D8);
const darkBackground = Color(0xFF17151F);
const secureStorage = FlutterSecureStorage();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ToonMakerApp());
}

class ToonMakerApp extends StatelessWidget {
  const ToonMakerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ToonMaker Studio V2',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// STORAGE

class ProjectStore {
  static Future<Directory> folder() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/ToonMakerProjects');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String safeName(String name) =>
      name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  static Future<File> projectFile(String name) async {
    final dir = await folder();
    return File('${dir.path}/${safeName(name)}.json');
  }

  static Future<void> save(AnimationProject project) async {
    final file = await projectFile(project.name);
    await file.writeAsString(jsonEncode(project.toJson()));
  }

  static Future<AnimationProject?> load(String name) async {
    final file = await projectFile(name);
    if (!await file.exists()) return null;
    return AnimationProject.fromJson(
      jsonDecode(await file.readAsString()),
    );
  }

  static Future<List<String>> list() async {
    final dir = await folder();
    return dir.listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
        .toList();
  }

  static Future<void> delete(String name) async {
    final file = await projectFile(name);
    if (await file.exists()) await file.delete();
  }

  static Future<String> saveCharacterImage(String sourcePath) async {
    final dir = await folder();
    final imageDir = Directory('${dir.path}/characters');
    if (!await imageDir.exists()) {
      await imageDir.create(recursive: true);
    }

    final extension = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'png';

    final filename =
        'character_${DateTime.now().microsecondsSinceEpoch}.$extension';

    final saved = await File(sourcePath).copy(
      '${imageDir.path}/$filename',
    );
    return saved.path;
  }
}

// DATA MODELS

class DrawStroke {
  List<Offset> points;
  Color color;
  double width;
  bool eraser;

  DrawStroke({
    required this.points,
    required this.color,
    required this.width,
    this.eraser = false,
  });

  Map<String, dynamic> toJson() => {
    'points': points.map((p) => [p.dx, p.dy]).toList(),
    'color': color.toARGB32(),
    'width': width,
    'eraser': eraser,
  };

  factory DrawStroke.fromJson(Map<String, dynamic> json) {
    return DrawStroke(
      points: (json['points'] as List)
          .map((p) => Offset(
                (p[0] as num).toDouble(),
                (p[1] as num).toDouble(),
              ))
          .toList(),
      color: Color((json['color'] as num).toInt()),
      width: (json['width'] as num).toDouble(),
      eraser: json['eraser'] == true,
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
      strokes: (json['strokes'] as List? ?? [])
          .map((s) => DrawStroke.fromJson(s))
          .toList(),
    );
  }
}

class CharacterLayer {
  String path;
  double x;
  double y;
  double scale;
  bool visible;

  CharacterLayer({
    required this.path,
    this.x = 0.35,
    this.y = 0.25,
    this.scale = 1.0,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
    'path': path,
    'x': x,
    'y': y,
    'scale': scale,
    'visible': visible,
  };

  factory CharacterLayer.fromJson(Map<String, dynamic> json) {
    return CharacterLayer(
      path: json['path'],
      x: (json['x'] as num?)?.toDouble() ?? 0.35,
      y: (json['y'] as num?)?.toDouble() ?? 0.25,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      visible: json['visible'] != false,
    );
  }
}

class AnimationProject {
  String name;
  List<FrameData> frames;
  List<CharacterLayer> characters;
  int fps;
  bool loop;

  AnimationProject({
    required this.name,
    List<FrameData>? frames,
    List<CharacterLayer>? characters,
    this.fps = 12,
    this.loop = true,
  }) : frames = frames ?? [FrameData()],
       characters = characters ?? [];

  Map<String, dynamic> toJson() => {
    'name': name,
    'fps': fps,
    'loop': loop,
    'frames': frames.map((f) => f.toJson()).toList(),
    'characters': characters.map((c) => c.toJson()).toList(),
  };

  factory AnimationProject.fromJson(Map<String, dynamic> json) {
    return AnimationProject(
      name: json['name'] ?? 'My Project',
      fps: (json['fps'] as num?)?.toInt() ?? 12,
      loop: json['loop'] != false,
      frames: (json['frames'] as List? ?? [])
          .map((f) => FrameData.fromJson(f))
          .toList(),
      characters: (json['characters'] as List? ?? [])
          .map((c) => CharacterLayer.fromJson(c))
          .toList(),
    );
  }
}

// HOME SCREEN

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<String> projects = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final items = await ProjectStore.list();
    if (!mounted) return;
    setState(() {
      projects = items;
      loading = false;
    });
  }

  Future<void> createProject() async {
    final controller = TextEditingController(text: 'My Animation');

    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Project'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Project Name'),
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

    if (name == null) return;
    final project = AnimationProject(name: name);
    await ProjectStore.save(project);
    await openProject(project);
  }

  Future<void> openProject(AnimationProject project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DrawingEditor(project: project),
      ),
    );
    refresh();
  }

  Future<void> openSavedProject(String name) async {
    final project = await ProjectStore.load(name);
    if (project != null) await openProject(project);
  }

  Future<void> deleteProject(String name) async {
    await ProjectStore.delete(name);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ToonMaker Studio V2',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createProject,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : projects.isEmpty
              ? const Center(
                  child: Text('এখনও কোনো project সেভ করা হয়নি।'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: projects.length,
                  itemBuilder: (context, index) {
                    final name = projects[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.movie_creation_outlined,
                          color: purple,
                        ),
                        title: Text(name),
                        subtitle: const Text('Saved Project'),
                        onTap: () => openSavedProject(name),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => deleteProject(name),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

// SETTINGS AND API KEY

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final controller = TextEditingController();
  bool obscure = true;
  bool saving = false;
  bool testing = false;
  bool hasKey = false;

  @override
  void initState() {
    super.initState();
    loadKey();
  }

  Future<void> loadKey() async {
    final key = await secureStorage.read(key: 'gemini_api_key');
    if (!mounted) return;
    setState(() {
      hasKey = key != null && key.isNotEmpty;
    });
  }

  Future<void> saveKey() async {
    final key = controller.text.trim();
    if (key.isEmpty) {
      message('Please enter your API Key');
      return;
    }

    setState(() => saving = true);
    try {
      await secureStorage.write(
        key: 'gemini_api_key',
        value: key,
      );
      if (!mounted) return;
      setState(() {
        hasKey = true;
        controller.clear();
      });
      message('API Key saved on this device');
    } catch (e) {
      message('Could not save API Key: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> testKey() async {
    final typedKey = controller.text.trim();
    final key = typedKey.isNotEmpty
        ? typedKey
        : await secureStorage.read(key: 'gemini_api_key');

    if (key == null || key.isEmpty) {
      message('First enter or save your API Key');
      return;
    }

    setState(() => testing = true);

    HttpClient? client;
    try {
      client = HttpClient();
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/'
        'models/gemini-3.8-flash:generateContent',
      );

      final request = await client.postUrl(uri);
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('x-goog-api-key', key);

      request.write(jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': 'Reply with the word OK.'}
            ]
          }
        ]
      }));

      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (!mounted) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        message('API connection successful!');
      } else {
        message('API error ${response.statusCode}: ${body.length > 180 ? body.substring(0, 180) : body}');
      }
    } catch (e) {
      message('Connection failed: $e');
    } finally {
      client?.close(force: true);
      if (mounted) setState(() => testing = false);
    }
  }

  Future<void> deleteKey() async {
    await secureStorage.delete(key: 'gemini_api_key');
    if (!mounted) return;
    setState(() => hasKey = false);
    message('Saved API Key deleted');
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.auto_awesome, size: 55, color: purple),
          const SizedBox(height: 12),
          const Text(
            'Google AI Studio',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Enter your Gemini API Key. It will be stored securely on this device.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          TextField(
            controller: controller,
            obscureText: obscure,
            decoration: InputDecoration(
              labelText: 'Gemini API Key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  obscure ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => obscure = !obscure),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: saving ? null : saveKey,
            icon: const Icon(Icons.save),
            label: Text(saving ? 'Saving...' : 'Save API Key'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: testing ? null : testKey,
            icon: const Icon(Icons.wifi_tethering),
            label: Text(testing ? 'Testing...' : 'Test API Key'),
          ),
          const SizedBox(height: 12),
          if (hasKey)
            ListTile(
              leading: const Icon(Icons.verified, color: Colors.green),
              title: const Text('API Key saved'),
              subtitle: const Text('A key is stored on this device.'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: deleteKey,
              ),
            )
          else
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('No API Key saved'),
            ),
          const SizedBox(height: 16),
          const Text(
            'Never share your API Key or upload it to GitHub. '
            'A key stored inside a mobile app is not fully protected '
            'from extraction. A backend is recommended for production.',
            style: TextStyle(color: Colors.orangeAccent),
          ),
        ],
      ),
    );
  }
}

// DRAWING EDITOR

class DrawingEditor extends StatefulWidget {
  final AnimationProject project;

  const DrawingEditor({super.key, required this.project});

  @override
  State<DrawingEditor> createState() => _DrawingEditorState();
}

class _DrawingEditorState extends State<DrawingEditor> {
  int selectedFrame = 0;
  int selectedCharacter = -1;

  Color selectedColor = Colors.black;
  double brushSize = 4;
  bool eraser = false;
  bool onionSkin = false;
  bool playing = false;

  Timer? timer;
  DrawStroke? activeStroke;

  FrameData get current => widget.project.frames[selectedFrame];

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> saveProject() async {
    await ProjectStore.save(widget.project);
  }

  Future<void> importCharacter() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    try {
      final savedPath =
          await ProjectStore.saveCharacterImage(picked.path);

      if (!mounted) return;
      setState(() {
        widget.project.characters.add(CharacterLayer(path: savedPath));
        selectedCharacter = widget.project.characters.length - 1;
      });
      await saveProject();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Image import failed: $e')),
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

  void deleteFrame() {
    if (widget.project.frames.length <= 1) return;
    setState(() {
      widget.project.frames.removeAt(selectedFrame);
      if (selectedFrame >= widget.project.frames.length) {
        selectedFrame = widget.project.frames.length - 1;
      }
    });
    saveProject();
  }

  void startPlayback() {
    if (widget.project.frames.length <= 1) return;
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
          stopPlayback();
        }
      },
    );
  }

  void stopPlayback() {
    timer?.cancel();
    timer = null;
    if (mounted) setState(() => playing = false);
  }

  void addPoint(Offset localPosition, Size size, {bool start = false}) {
    final point = Offset(
      (localPosition.dx / size.width).clamp(0.0, 1.0),
      (localPosition.dy / size.height).clamp(0.0, 1.0),
    );

    setState(() {
      if (start) {
        activeStroke = DrawStroke(
          points: [point],
          color: selectedColor,
          width: brushSize,
          eraser: eraser,
        );
        current.strokes.add(activeStroke!);
      } else {
        activeStroke?.points.add(point);
      }
    });
  }

  void finishStroke() {
    activeStroke = null;
    saveProject();
  }

  void moveCharacter(
    CharacterLayer character,
    Offset delta,
    Size canvasSize,
  ) {
    setState(() {
      character.x =
          (character.x + delta.dx / canvasSize.width).clamp(0.0, 0.85);
      character.y =
          (character.y + delta.dy / canvasSize.height).clamp(0.0, 0.85);
    });
  }

  void removeCharacter() {
    if (selectedCharacter < 0 ||
        selectedCharacter >= widget.project.characters.length) {
      return;
    }
    setState(() {
      widget.project.characters.removeAt(selectedCharacter);
      selectedCharacter = -1;
    });
    saveProject();
  }

  Widget colorButton(Color color) {
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedColor = color;
          eraser = false;
        });
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        width: 25,
        height: 25,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selectedColor == color && !eraser
                ? Colors.amber
                : Colors.white54,
            width: selectedColor == color && !eraser ? 3 : 1,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          IconButton(
            tooltip: 'Import Character',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: importCharacter,
          ),
          IconButton(
            tooltip: 'Save Project',
            icon: const Icon(Icons.save),
            onPressed: () async {
              await saveProject();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Project Saved')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // TOOLBAR
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Brush',
                    onPressed: () => setState(() => eraser = false),
                    icon: Icon(
                      Icons.brush,
                      color: !eraser ? Colors.amber : Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eraser',
                    onPressed: () => setState(() => eraser = true),
                    icon: Icon(
                      Icons.cleaning_services,
                      color: eraser ? Colors.amber : Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Undo',
                    onPressed: () {
                      if (current.strokes.isNotEmpty) {
                        setState(() => current.strokes.removeLast());
                        saveProject();
                      }
                    },
                    icon: const Icon(Icons.undo),
                  ),
                  IconButton(
                    tooltip: 'Clear Frame',
                    onPressed: () {
                      setState(() => current.strokes.clear());
                      saveProject();
                    },
                    icon: const Icon(Icons.delete_sweep),
                  ),
                  IconButton(
                    tooltip: 'Import Character',
                    onPressed: importCharacter,
                    icon: const Icon(Icons.add_photo_alternate),
                  ),
                ],
              ),
            ),

            // COLORS
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                colorButton(Colors.black),
                colorButton(Colors.red),
                colorButton(Colors.blue),
                colorButton(Colors.green),
                colorButton(Colors.orange),
                colorButton(Colors.purple),
              ],
            ),

            // BRUSH SIZE
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Text('Brush'),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 25,
                      value: brushSize,
                      onChanged: (value) {
                        setState(() => brushSize = value);
                      },
                    ),
                  ),
                  Text(brushSize.toStringAsFixed(0)),
                ],
              ),
            ),

            // CANVAS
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
                        border: Border.all(color: purple, width: 2),
                      ),
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          if (onionSkin && selectedFrame > 0)
                            Positioned.fill(
                              child: CustomPaint(
                                painter: DrawingPainter(
                                  widget.project.frames[selectedFrame - 1]
                                      .strokes,
                                  opacity: 0.22,
                                ),
                              ),
                            ),
                          Positioned.fill(
                            child: CustomPaint(
                              painter: DrawingPainter(current.strokes),
                            ),
                          ),
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onPanStart: (details) {
                                addPoint(
                                  details.localPosition,
                                  canvasSize,
                                  start: true,
                                );
                              },
                              onPanUpdate: (details) {
                                addPoint(
                                  details.localPosition,
                                  canvasSize,
                                );
                              },
                              onPanEnd: (_) => finishStroke(),
                            ),
                          ),
                          ...List.generate(
                            widget.project.characters.length,
                            (index) {
                              final character =
                                  widget.project.characters[index];

                              if (!character.visible) {
                                return const SizedBox.shrink();
                              }

                              final imageWidth =
                                  canvasSize.width * 0.25 * character.scale;
                              final imageHeight =
                                  canvasSize.height * 0.55 * character.scale;

                              return Positioned(
                                left: character.x * canvasSize.width,
                                top: character.y * canvasSize.height,
                                width: imageWidth,
                                height: imageHeight,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() => selectedCharacter = index);
                                  },
                                  onPanStart: (_) {
                                    setState(() => selectedCharacter = index);
                                  },
                                  onPanUpdate: (details) {
                                    moveCharacter(
                                      character,
                                      details.delta,
                                      canvasSize,
                                    );
                                  },
                                  onPanEnd: (_) => saveProject(),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: selectedCharacter == index
                                          ? Border.all(
                                              color: Colors.blue,
                                              width: 2,
                                            )
                                          : null,
                                    ),
                                    child: Image.file(
                                      File(character.path),
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) =>
                                          const Center(
                                        child: Icon(
                                          Icons.broken_image,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

            // CHARACTER LAYERS
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              color: const Color(0xFF24212F),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.layers, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Character Layers',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: importCharacter,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  if (widget.project.characters.isEmpty)
                    const Text(
                      'No character imported',
                      style: TextStyle(color: Colors.white54),
                    )
                  else
                    SizedBox(
                      height: 45,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.project.characters.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('Character ${index + 1}'),
                              selected: selectedCharacter == index,
                              onSelected: (_) {
                                setState(() => selectedCharacter = index);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  if (selectedCharacter >= 0 &&
                      selectedCharacter < widget.project.characters.length)
                    Row(
                      children: [
                        const Text('Size'),
                        Expanded(
                          child: Slider(
                            min: 0.5,
                            max: 2.0,
                            value: widget.project
                                .characters[selectedCharacter].scale
                                .clamp(0.5, 2.0),
                            onChanged: (value) {
                              setState(() {
                                widget.project.characters[selectedCharacter]
                                    .scale = value;
                              });
                            },
                            onChangeEnd: (_) => saveProject(),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Show / Hide',
                          onPressed: () {
                            setState(() {
                              final c = widget.project
                                  .characters[selectedCharacter];
                              c.visible = !c.visible;
                            });
                            saveProject();
                          },
                          icon: Icon(
                            widget.project.characters[selectedCharacter]
                                    .visible
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete Layer',
                          onPressed: removeCharacter,
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // PLAYBACK
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: playing ? stopPlayback : startPlayback,
                    icon: Icon(
                      playing ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                  const Text('FPS'),
                  const SizedBox(width: 6),
                  DropdownButton<int>(
                    value: widget.project.fps,
                    items: [6, 12, 24, 30].map((fps) {
                      return DropdownMenuItem(
                        value: fps,
                        child: Text('$fps'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => widget.project.fps = value);
                      if (playing) {
                        stopPlayback();
                        startPlayback();
                      }
                      saveProject();
                    },
                  ),
                  const Spacer(),
                  const Text('Loop'),
                  Switch(
                    value: widget.project.loop,
                    onChanged: (value) {
                      setState(() => widget.project.loop = value);
                      saveProject();
                    },
                  ),
                  const Text('Onion'),
                  Switch(
                    value: onionSkin,
                    onChanged: (value) {
                      setState(() => onionSkin = value);
                    },
                  ),
                ],
              ),
            ),

            // TIMELINE
            Container(
              height: 82,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 5),
              color: const Color(0xFF24212F),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Add Frame',
                    onPressed: addFrame,
                    icon: const Icon(
                      Icons.add_box,
                      color: Colors.greenAccent,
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
                            width: 58,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? purple
                                  : const Color(0xFF393444),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? Colors.white
                                    : Colors.white24,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.movie, size: 20),
                                Text('${index + 1}'),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete Frame',
                    onPressed: deleteFrame,
                    icon: const Icon(
                      Icons.remove_circle_outline,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// DRAWING PAINTER

class DrawingPainter extends CustomPainter {
  final List<DrawStroke> strokes;
  final double opacity;

  DrawingPainter(this.strokes, {this.opacity = 1.0});

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;

      final paint = Paint()
        ..color = stroke.eraser
            ? Colors.white.withOpacity(opacity)
            : stroke.color.withOpacity(opacity)
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      if (stroke.points.length == 1) {
        final point = Offset(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
        );
        canvas.drawCircle(
          point,
          stroke.width / 2,
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.fill,
        );
      } else {
        final path = ui.Path();
        path.moveTo(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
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

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}
