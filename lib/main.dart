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
    const accent = Color(0xFF55D6BE);
    const canvas = Color(0xFF0B1218);
    return MaterialApp(
      title: 'Trsync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          surface: const Color(0xFF111C24),
          primary: accent,
          secondary: const Color(0xFF7DB7FF),
        ),
        scaffoldBackgroundColor: canvas,
        dividerColor: const Color(0xFF25353F),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            color: Color(0xFFF4F8FA),
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
          titleMedium: TextStyle(
            color: Color(0xFFEAF1F4),
            fontWeight: FontWeight.w700,
          ),
          bodyMedium: TextStyle(color: Color(0xFFBAC7CD)),
          labelLarge: TextStyle(fontWeight: FontWeight.w700),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFF0D171E),
          hintStyle: TextStyle(color: Color(0xFF71838C)),
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF2A3C46)),
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF2A3C46)),
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: accent, width: 1.5),
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          disabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF202E36)),
            borderRadius: BorderRadius.all(Radius.circular(12)),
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
            setState(() => output += '$line\n');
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
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: value ? accent.withValues(alpha: 0.12) : const Color(0xFF0D171E),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: value
                  ? accent.withValues(alpha: 0.55)
                  : const Color(0xFF263740),
            ),
          ),
          child: Row(
            children: [
              Checkbox(
                value: value,
                onChanged: onChanged,
                visualDensity: VisualDensity.compact,
                activeColor: accent,
                side: const BorderSide(color: Color(0xFF5D707A)),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: value
                        ? const Color(0xFFF2FBF8)
                        : const Color(0xFFBAC7CD),
                    fontWeight: value ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF111C24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF263740)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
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
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  source ? Icons.upload_rounded : Icons.download_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              SizedBox(width: 112, child: _checkbox('SSH', enabled, onEnabled)),
            ],
          ),
          const SizedBox(height: 14),
          if (enabled) ...[
            SizedBox(
              width: 170,
              child: _checkbox('Use SSH Alias', alias, onAlias),
            ),
            const SizedBox(height: 10),
            if (alias)
              TextField(
                controller: aliasController,
                decoration: const InputDecoration(
                  labelText: 'SSH alias',
                  hintText: 'e.g. server1',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
              )
            else
              Column(
                children: [
                  if (narrow)
                    Column(
                      children: [
                        TextField(
                          controller: usernameController,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: hostController,
                          decoration: const InputDecoration(
                            labelText: 'Host',
                            prefixIcon: Icon(Icons.dns_outlined),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: usernameController,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: hostController,
                            decoration: const InputDecoration(
                              labelText: 'Host',
                              prefixIcon: Icon(Icons.dns_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: portController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Port',
                      hintText: '22',
                      prefixIcon: Icon(Icons.settings_ethernet_rounded),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: pathController,
            enabled: !isRunning,
            decoration: InputDecoration(
              labelText: source ? 'Source path' : 'Destination path',
              hintText: source
                  ? 'Local or remote source paths'
                  : 'Local or remote destination',
              prefixIcon: Icon(
                source ? Icons.folder_open_rounded : Icons.folder_rounded,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: isRunning ? null : () => _pickFolder(source: source),
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text('Browse folder'),
              ),
              if (source)
                OutlinedButton.icon(
                  onPressed: isRunning ? null : _pickFiles,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Choose files'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1218), Color(0xFF0E1921), Color(0xFF091116)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  narrow ? 16 : 28,
                  20,
                  narrow ? 16 : 28,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF111C24),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFF263740)),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.asset(
                              'assets/Logo.jpg',
                              width: 38,
                              height: 38,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Trsync',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  color: Color(0xFFF4F8FA),
                                ),
                              ),
                              Text(
                                'File synchronization',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: const Color(0xFF7F929C),
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: isRunning
                                ? const Color(0xFF55D6BE)
                                      .withValues(alpha: 0.12)
                                : const Color(0xFF1A252C),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isRunning
                                  ? const Color(0xFF55D6BE)
                                        .withValues(alpha: 0.5)
                                  : const Color(0xFF2A3C46),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isRunning
                                    ? Icons.sync_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 14,
                                color: isRunning
                                    ? const Color(0xFF55D6BE)
                                    : const Color(0xFF91A2AA),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isRunning ? 'Running' : 'Ready',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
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
                    const SizedBox(height: 14),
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
                    const SizedBox(height: 14),
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.tune_rounded,
                                size: 19,
                                color: Color(0xFF55D6BE),
                              ),
                              const SizedBox(width: 9),
                              Text(
                                'Transfer options',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final itemWidth = narrow
                                  ? (constraints.maxWidth - 8) / 2
                                  : (constraints.maxWidth - 16) / 3;
                              final options = [
                                (
                                  'Archive',
                                  archive,
                                  (bool? v) =>
                                      setState(() => archive = v ?? false),
                                ),
                                (
                                  'Verbose',
                                  verbose,
                                  (bool? v) =>
                                      setState(() => verbose = v ?? false),
                                ),
                                (
                                  'Delete',
                                  deleteFiles,
                                  (bool? v) =>
                                      setState(() => deleteFiles = v ?? false),
                                ),
                                (
                                  'Dry Run',
                                  dryRun,
                                  (bool? v) =>
                                      setState(() => dryRun = v ?? false),
                                ),
                                (
                                  'Show Progress',
                                  showProgress,
                                  (bool? v) =>
                                      setState(() => showProgress = v ?? false),
                                ),
                                (
                                  'Recursive',
                                  recursive,
                                  (bool? v) =>
                                      setState(() => recursive = v ?? false),
                                ),
                                (
                                  'Fsync',
                                  fsync,
                                  (bool? v) =>
                                      setState(() => fsync = v ?? false),
                                ),
                              ];
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final option in options)
                                    SizedBox(
                                      width: itemWidth,
                                      child: _checkbox(
                                        option.$1,
                                        option.$2,
                                        option.$3,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF55D6BE),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x3355D6BE),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: FilledButton.icon(
                        onPressed: isRunning ? null : _runRsync,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: Colors.transparent,
                          foregroundColor: const Color(0xFF09201C),
                          disabledBackgroundColor: Colors.transparent,
                          disabledForegroundColor: const Color(0xFF09201C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          'Run rsync',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    if (Platform.isLinux) ...[
                      const SizedBox(height: 14),
                      _panel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _statusChip(
                              icon: Icons.memory_rounded,
                              label: 'Dirty',
                              value: dirty.isEmpty ? 'Reading...' : dirty,
                            ),
                            _statusChip(
                              icon: Icons.sync_alt_rounded,
                              label: 'Writeback',
                              value: writeback.isEmpty
                                  ? 'Reading...'
                                  : writeback,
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
                    const SizedBox(height: 14),
                    _panel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(
                              () => outputExpanded = !outputExpanded,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.terminal_rounded,
                                    size: 19,
                                    color: Color(0xFF55D6BE),
                                  ),
                                  const SizedBox(width: 9),
                                  const Text(
                                    'Output',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFEAF1F4),
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    outputExpanded
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    color: const Color(0xFF91A2AA),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (outputExpanded) ...[
                            const SizedBox(height: 8),
                            Container(
                              height: 360,
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF071014),
                                border: Border.all(
                                  color: const Color(0xFF263740),
                                ),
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
                                    height: 1.45,
                                    color: Color(0xFFBED0D6),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0D171E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF263740)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF55D6BE)),
          const SizedBox(width: 8),
          Text(
            '$label:',
            style: const TextStyle(
              color: Color(0xFF91A2AA),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFEAF1F4),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
