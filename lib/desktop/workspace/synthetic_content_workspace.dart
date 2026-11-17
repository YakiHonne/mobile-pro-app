import 'package:flutter/material.dart';

import 'desktop_workspace_shell.dart';

/// A disposable workspace for exercising pane navigation without an account.
/// Drafts exist only for the lifetime of this widget and never reach storage.
class SyntheticContentWorkspace extends StatefulWidget {
  const SyntheticContentWorkspace({super.key});

  @override
  State<SyntheticContentWorkspace> createState() =>
      _SyntheticContentWorkspaceState();
}

class _SyntheticContentWorkspaceState extends State<SyntheticContentWorkspace> {
  String? _title;
  String? _body;

  @override
  Widget build(BuildContext context) => DesktopWorkspaceShell(
    mainBuilder: (context) => Scaffold(
      appBar: AppBar(title: const Text('Content · Articles')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Disposable example content. Drafts are kept in memory only.',
          ),
          const SizedBox(height: 16),
          if (_title != null)
            ListTile(
              title: Text(_title!.isEmpty ? 'Untitled draft' : _title!),
              subtitle: const Text('Example draft · in memory'),
              onTap: () => _openEditor(context),
            )
          else
            const Text('No example drafts yet.'),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: () => _openEditor(context),
              child: Text(
                _title == null ? 'New example draft' : 'Edit example draft',
              ),
            ),
          ),
        ],
      ),
    ),
    companionBuilder: (_) => const _GuidePage(),
  );

  void _openEditor(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ExampleEditor(
          title: _title ?? '',
          body: _body ?? '',
          onSave: (title, body) => setState(() {
            _title = title;
            _body = body;
          }),
        ),
      ),
    );
  }
}

class _ExampleEditor extends StatefulWidget {
  const _ExampleEditor({
    required this.title,
    required this.body,
    required this.onSave,
  });
  final String title;
  final String body;
  final void Function(String, String) onSave;

  @override
  State<_ExampleEditor> createState() => _ExampleEditorState();
}

class _ExampleEditorState extends State<_ExampleEditor> {
  late final _title = TextEditingController(text: widget.title);
  late final _body = TextEditingController(text: widget.body);

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Example article editor')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('This example is not saved to your account or device.'),
        TextField(
          controller: _title,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        TextField(
          controller: _body,
          decoration: const InputDecoration(labelText: 'Article'),
          minLines: 5,
          maxLines: null,
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: () {
              widget.onSave(_title.text, _body.text);
              Navigator.of(context).pop();
            },
            child: const Text('Keep example in memory'),
          ),
        ),
      ],
    ),
  );
}

class _GuidePage extends StatelessWidget {
  const _GuidePage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Writing guide')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Start with a clear title, then develop one idea at a time.',
        ),
        const SizedBox(height: 12),
        const Text('Account drafts belong to the selected account.'),
        ListTile(
          title: const Text('Planning an article'),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const _GuideTopic())),
        ),
      ],
    ),
  );
}

class _GuideTopic extends StatelessWidget {
  const _GuideTopic();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Planning an article')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Choose a reader, a main point, and a few supporting details.',
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Example outline')),
                body: const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Introduction · Details · Conclusion'),
                ),
              ),
            ),
          ),
          child: const Text('View example outline'),
        ),
      ],
    ),
  );
}
