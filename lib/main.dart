import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

void main() {
  runApp(const TrsyncApp());
}

class TrsyncApp extends StatelessWidget {
  const TrsyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    const teal = Color(0xFF009688);
    return MaterialApp(
      title: 'Trsync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          brightness: Brightness.dark,
          surface: const Color(0xFF445B5E),
        ),
        scaffoldBackgroundColor: const Color(0xFF445B5E),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFF33484A),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: teal),
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: teal),
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
        ),
      ),
      home: const TrsyncHome(),
    );
  }
}

class TrsyncHome extends StatefulWidget {
  const TrsyncHome({super.key});

  @override
  State<TrsyncHome> createState() => _TrsyncHomeState();
}

class _TrsyncHomeState extends State<TrsyncHome> {
  final sourceController = TextEditingController(text: '/home/File.txt');
  final destinationController = TextEditingController(text: '/home/');
  final sourceAliasController = TextEditingController();
  final destinationAliasController = TextEditingController();
  final sourceUsernameController = TextEditingController();
  final destinationUsernameController = TextEditingController();
  final sourceHostController = TextEditingController();
  final destinationHostController = TextEditingController();
  final sourcePortController = TextEditingController(text: '22');
  final destinationPortController = TextEditingController(text: '22');

  bool sourceSsh = false;
  bool destinationSsh = false;
  bool sourceAlias = true;
  bool destinationAlias = true;
  bool archive = false;
  bool verbose = true;
  bool deleteFiles = false;
  bool dryRun = false;
  bool showProgress = true;
  bool recursive = true;
  bool fsync = false;
  bool isRunning = false;
  bool outputExpanded = false;
  double percentage = 0;
  String speed = '';
  String currentFile = '';
  String output = '';
  String dirty = '';
  String writeback = '';
  String? memoryError;
  Timer? dirtyTimer;

  @override
  void initState() {
    super.initState();
    if (Platform.isLinux) {
      _readMemory();
      dirtyTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _readMemory(),
      );
    }
  }

  @override
  void dispose() {
    dirtyTimer?.cancel();
    for (final controller in [
      sourceController,
      destinationController,
      sourceAliasController,
      destinationAliasController,
      sourceUsernameController,
      destinationUsernameController,
      sourceHostController,
      destinationHostController,
      sourcePortController,
      destinationPortController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _readMemory() async {
    try {
      final lines = await File('/proc/meminfo').readAsLines();
      String nextDirty = '';
      String nextWriteback = '';
      for (final line in lines) {
        if (line.startsWith('Dirty:')) {
          nextDirty = _formatMemory(line.substring(6).trim());
        }
        if (line.startsWith('Writeback:')) {
          nextWriteback = _formatMemory(line.substring(10).trim());
        }
      }
      if (mounted) {
        setState(() {
          dirty = nextDirty;
          writeback = nextWriteback;
          memoryError = null;
        });
      }
    } on FileSystemException catch (error) {
      if (mounted) {
        setState(
          () => memoryError = 'Unable to read memory status: ${error.message}',
        );
      }
    }
  }

  String _formatMemory(String value) {
    final match = RegExp(
      r'^([\d.]+)\s*kB$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return value;
    final kb = double.tryParse(match.group(1) ?? '') ?? 0;
    final bytes = kb * 1024;
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(2)} KB';
    }
    return '${bytes.toStringAsFixed(0)} B';
  }

  List<String> _sourcePaths() {
    return sourceController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  Future<void> _pickFolder({required bool source}) async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: source
          ? 'Select Source Folder'
          : 'Select Destination Folder',
    );
    final path = uri?.toFilePath(windows: Platform.isWindows);
    if (path == null) return;
    if (source) {
      setState(() => sourceController.text = path);
    } else {
      setState(() => destinationController.text = path);
    }
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.pickFiles(
      dialogTitle: 'Select Source Files',
    );
    final paths = result.map((file) => file.path).whereType<String>().toList();
    if (paths.isNotEmpty) {
      setState(() => sourceController.text = paths.join(','));
    }
  }

  String? _validationError() {
    if (_sourcePaths().isEmpty || destinationController.text.trim().isEmpty) {
      return 'Please enter both source and destination paths';
    }
    if (sourceSsh && sourceAlias && sourceAliasController.text.trim().isEmpty) {
      return 'Please enter SSH alias for source';
    }
    if (sourceSsh &&
        !sourceAlias &&
        (sourceUsernameController.text.trim().isEmpty ||
            sourceHostController.text.trim().isEmpty)) {
      return 'Please enter SSH username and host for source';
    }
    if (destinationSsh &&
        destinationAlias &&
        destinationAliasController.text.trim().isEmpty) {
      return 'Please enter SSH alias for destination';
    }
    if (destinationSsh &&
        !destinationAlias &&
        (destinationUsernameController.text.trim().isEmpty ||
            destinationHostController.text.trim().isEmpty)) {
      return 'Please enter SSH username and host for destination';
    }
    return null;
  }

  void _parseProgress(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    final match = RegExp(r'([\d,]+)\s+(\d+)%\s+([\d.]+[KMGT]?B/s)?')
        .firstMatch(trimmed);
    if (match != null) {
      setState(() {
        percentage = (int.tryParse(match.group(2) ?? '0') ?? 0)
            .toDouble()
            .clamp(0, 100);
        speed = match.group(3) ?? '';
      });
      return;
    }
    if (!trimmed.contains('%') &&
        !trimmed.contains('xfr#') &&
        !trimmed.startsWith('sent') &&
        !trimmed.startsWith('total') &&
        trimmed.length < 200 &&
        !trimmed.contains('bytes/sec')) {
      setState(() => currentFile = trimmed);
    }
  }

  Future<void> _runRsync() async {
    final error = _validationError();
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    setState(() {
      isRunning = true;
      output = '';
      percentage = 0;
      speed = '';
      currentFile = '';
    });

    final arguments = <String>[];
    if (archive) arguments.add('--archive');
    if (verbose) arguments.add('--verbose');
    if (deleteFiles) arguments.add('--delete');
    if (dryRun) arguments.add('--dry-run');
    if (showProgress) arguments.addAll(['--progress', '--info=progress2']);
    if (recursive) arguments.add('--recursive');
    if (fsync) arguments.add('--fsync');

    if (sourceSsh) {
      if (sourceAlias) {
        final alias = sourceAliasController.text.trim();
        for (final source in _sourcePaths()) {
          arguments.add('$alias:$source');
        }
      } else {
        final username = sourceUsernameController.text.trim();
        final host = sourceHostController.text.trim();
        final port = int.tryParse(sourcePortController.text.trim());
        arguments.add('-e');
        arguments.add(
          port == null ? 'ssh -l $username' : 'ssh -p $port -l $username',
        );
        for (final source in _sourcePaths()) {
          arguments.add('$host:$source');
        }
      }
    } else {
      arguments.addAll(_sourcePaths());
    }

    if (destinationSsh) {
      if (destinationAlias) {
        final alias = destinationAliasController.text.trim();
        arguments.add('$alias:${destinationController.text.trim()}');
      } else {
        final username = destinationUsernameController.text.trim();
        final host = destinationHostController.text.trim();
        final port = int.tryParse(destinationPortController.text.trim());
        arguments.add('-e');
        arguments.add(
          port == null ? 'ssh -l $username' : 'ssh -p $port -l $username',
        );
        arguments.add('$host:${destinationController.text.trim()}');
      }
    } else {
      arguments.add(destinationController.text.trim());
    }

    try {
      final process = await Process.start('rsync', arguments);
      final stdoutSubscription = process.stdout
          .transform(const Utf8Decoder())
          .transform(const LineSplitter())
          .listen((line) {
            if (!mounted) return;
            setState(() {
              if (!showProgress || !RegExp(r'\d+%').hasMatch(line)) {
                output += '$line\n';
              }
            });
            if (showProgress) _parseProgress(line);
          });
      final stderrSubscription = process.stderr
          .transform(const Utf8Decoder())
          .transform(const LineSplitter())
          .listen((line) {
            if (!mounted) return;
            setState(() => output += '\nERROR: $line\n');
          });
      final exitCode = await process.exitCode;
      await stdoutSubscription.cancel();
      await stderrSubscription.cancel();
      if (!mounted) return;
      setState(() {
        if (exitCode == 0) {
          output += '\n✅ Rsync completed successfully!\n';
          percentage = 100;
        } else {
          output += '\n❌ Failed: Rsync exited with code $exitCode\n';
        }
        isRunning = false;
      });
    } on ProcessException catch (error) {
      if (!mounted) return;
      setState(() {
        output += '\n❌ Failed: ${error.message}\n';
        isRunning = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        output += '\n❌ Failed: $error\n';
        isRunning = false;
      });
    }
  }

  Widget _checkbox(String label, bool value, ValueChanged<bool?> onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(value: value, onChanged: onChanged),
        Flexible(
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: Text(label),
          ),
        ),
      ],
    );
  }

  Widget _sshSection({
    required String title,
    required bool enabled,
    required ValueChanged<bool?> onEnabled,
    required bool alias,
    required ValueChanged<bool?> onAlias,
    required TextEditingController aliasController,
    required TextEditingController usernameController,
    required TextEditingController hostController,
    required TextEditingController portController,
    required TextEditingController pathController,
    required bool source,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            _checkbox('SSH', enabled, onEnabled),
          ],
        ),
        const SizedBox(height: 8),
        if (enabled) ...[
          _checkbox('Use SSH Alias', alias, onAlias),
          const SizedBox(height: 8),
          if (alias)
            TextField(
              controller: aliasController,
              decoration: const InputDecoration(
                hintText: 'SSH Alias (e.g., server1)',
              ),
            )
          else
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: usernameController,
                        decoration: const InputDecoration(hintText: 'Username'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: hostController,
                        decoration: const InputDecoration(hintText: 'Host'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: portController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'Port (default: 22)',
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: pathController,
                enabled: !isRunning,
                decoration: InputDecoration(
                  hintText: source
                      ? 'Remote or local source paths'
                      : 'Remote or local destination',
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: isRunning ? null : () => _pickFolder(source: source),
              icon: const Text('📁'),
              label: const Text('Folder'),
            ),
            if (source) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: isRunning ? null : _pickFiles,
                icon: const Text('📄'),
                label: const Text('Files'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/Logo.jpg',
                          width: 40,
                          height: 40,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Trsync',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _sshSection(
                    title: 'Source Path',
                    enabled: sourceSsh,
                    onEnabled: (value) =>
                        setState(() => sourceSsh = value ?? false),
                    alias: sourceAlias,
                    onAlias: (value) =>
                        setState(() => sourceAlias = value ?? false),
                    aliasController: sourceAliasController,
                    usernameController: sourceUsernameController,
                    hostController: sourceHostController,
                    portController: sourcePortController,
                    pathController: sourceController,
                    source: true,
                  ),
                  const SizedBox(height: 20),
                  _sshSection(
                    title: 'Destination Path',
                    enabled: destinationSsh,
                    onEnabled: (value) =>
                        setState(() => destinationSsh = value ?? false),
                    alias: destinationAlias,
                    onAlias: (value) =>
                        setState(() => destinationAlias = value ?? false),
                    aliasController: destinationAliasController,
                    usernameController: destinationUsernameController,
                    hostController: destinationHostController,
                    portController: destinationPortController,
                    pathController: destinationController,
                    source: false,
                  ),
                  const SizedBox(height: 20),
                  GridView.count(
                    crossAxisCount: narrow ? 2 : 3,
                    shrinkWrap: true,
                    childAspectRatio: narrow ? 3.2 : 4,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 8,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _checkbox(
                        'Archive',
                        archive,
                        (v) => setState(() => archive = v ?? false),
                      ),
                      _checkbox(
                        'Verbose',
                        verbose,
                        (v) => setState(() => verbose = v ?? false),
                      ),
                      _checkbox(
                        'Delete',
                        deleteFiles,
                        (v) => setState(() => deleteFiles = v ?? false),
                      ),
                      _checkbox(
                        'Dry Run',
                        dryRun,
                        (v) => setState(() => dryRun = v ?? false),
                      ),
                      _checkbox(
                        'Show Progress',
                        showProgress,
                        (v) => setState(() => showProgress = v ?? false),
                      ),
                      _checkbox(
                        'Recursive',
                        recursive,
                        (v) => setState(() => recursive = v ?? false),
                      ),
                      _checkbox(
                        'Fsync',
                        fsync,
                        (v) => setState(() => fsync = v ?? false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: isRunning ? null : _runRsync,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(isRunning ? 'Running...' : 'Run rsync'),
                  ),
                  if (Platform.isLinux) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFF009688)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          Text(
                            '💾 Dirty: ${dirty.isEmpty ? 'Reading…' : dirty}',
                          ),
                          Text(
                            '📝 Writeback: ${writeback.isEmpty ? 'Reading…' : writeback}',
                          ),
                          if (memoryError != null)
                            Text(
                              memoryError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (showProgress && (isRunning || percentage > 0)) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFF009688)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(value: percentage / 100),
                          if (currentFile.isNotEmpty) Text('📄 $currentFile'),
                          if (speed.isNotEmpty) Text('⚡ Speed: $speed'),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => outputExpanded = !outputExpanded),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Row(
                      children: [
                        const Text('Output'),
                        const Spacer(),
                        Icon(
                          outputExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                  if (outputExpanded)
                    Container(
                      height: 360,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        border: Border.all(color: const Color(0xFF009688)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          output.isEmpty
                              ? 'Click "Run rsync" to start...'
                              : output,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
