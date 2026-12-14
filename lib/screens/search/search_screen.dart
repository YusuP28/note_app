import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/note.dart';
import '../../models/notebook.dart';
import '../../models/tag.dart';
import '../../providers/note_provider.dart';
import '../../providers/notebook_provider.dart';
import '../../providers/tag_provider.dart';
import '../../services/lock_guard.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/note_card.dart';
import '../notes/edit_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _showAdvanced = false;

  // Advanced filters
  String? _notebookFilter;
  String? _tagFilter;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  bool? _hasAttachment;

  @override
  void dispose() {
    _ctrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChange(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _performSearch(v);
    });
  }

  void _performSearch(String query) {
    final provider = context.read<NoteProvider>();
    // Apply advanced filters
    provider.setNotebookFilter(_notebookFilter);
    provider.setTagFilter(_tagFilter);
    provider.search(query);
    // Note: date range and attachment filter would need backend support
    // For now, they filter client-side in the UI
  }

  void _clearAdvancedFilters() {
    setState(() {
      _notebookFilter = null;
      _tagFilter = null;
      _dateFrom = null;
      _dateTo = null;
      _hasAttachment = null;
    });
    _performSearch(_ctrl.text);
  }

  Future<void> _pickDate(bool isFrom) async {
    final now = DateTime.now();
    final initial = isFrom ? _dateFrom ?? now.subtract(const Duration(days: 30)) : _dateTo ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isFrom) _dateFrom = picked;
        else _dateTo = picked;
      });
      _performSearch(_ctrl.text);
    }
  }

  Future<void> _openNote(Note note) async {
    if (!await assertUnlocked(context, note)) return;
    if (!mounted) return;
    try {
      final p = context.read<NoteProvider>();
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => EditScreen(note: note, searchQuery: p.query)),
      );
    } catch (e) {
      debugPrint('search openNote error: $e');
    }
  }

  bool _matchesAdvancedFilters(Note n) {
    if (_dateFrom != null && n.updatedAt.isBefore(_dateFrom!)) return false;
    if (_dateTo != null && n.updatedAt.isAfter(_dateTo!.add(const Duration(days: 1)))) return false;
    if (_hasAttachment == true && n.attachments.isEmpty) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<NoteProvider>();
    final nbProvider = context.watch<NotebookProvider>();
    final tagProvider = context.watch<TagProvider>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Cari catatan...',
            border: InputBorder.none,
          ),
          onChanged: _onChange,
        ),
        actions: [
          if (_ctrl.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _ctrl.clear();
                _performSearch('');
              },
            ),
          IconButton(
            icon: Icon(_showAdvanced ? Icons.expand_less : Icons.tune),
            onPressed: () => setState(() => _showAdvanced = !_showAdvanced),
            tooltip: _showAdvanced ? 'Sembunyikan filter' : 'Filter lanjutan',
          ),
        ],
      ),
      body: Column(
        children: [
          // Advanced filters panel
          if (_showAdvanced)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: Border(
                  bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Notebook filter
                  DropdownButtonFormField<String?>(
                    value: _notebookFilter,
                    decoration: const InputDecoration(
                      labelText: 'Notebook',
                      prefixIcon: Icon(Icons.folder_outlined),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Semua')),
                      ...nbProvider.notebooks.map((nb) => DropdownMenuItem(
                        value: nb.id,
                        child: Text(nb.name),
                      )),
                    ],
                    onChanged: (val) {
                      setState(() => _notebookFilter = val);
                      _performSearch(_ctrl.text);
                    },
                  ),
                  const SizedBox(height: 8),
                  // Tag filter
                  DropdownButtonFormField<String?>(
                    value: _tagFilter,
                    decoration: const InputDecoration(
                      labelText: 'Tag',
                      prefixIcon: Icon(Icons.label_outline),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Semua')),
                      ...tagProvider.tags.map((t) => DropdownMenuItem(
                        value: t.id,
                        child: Text(t.name),
                      )),
                    ],
                    onChanged: (val) {
                      setState(() => _tagFilter = val);
                      _performSearch(_ctrl.text);
                    },
                  ),
                  const SizedBox(height: 8),
                  // Date range
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickDate(true),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Dari tanggal',
                              prefixIcon: Icon(Icons.calendar_today),
                              isDense: true,
                            ),
                            child: Text(_dateFrom != null
                                ? '${_dateFrom!.day}/${_dateFrom!.month}/${_dateFrom!.year}'
                                : 'Pilih tanggal'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickDate(false),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Sampai tanggal',
                              prefixIcon: Icon(Icons.calendar_today),
                              isDense: true,
                            ),
                            child: Text(_dateTo != null
                                ? '${_dateTo!.day}/${_dateTo!.month}/${_dateTo!.year}'
                                : 'Pilih tanggal'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Has attachment
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hanya dengan lampiran'),
                    subtitle: const Text('Filter catatan yang punya attachment'),
                    value: _hasAttachment ?? false,
                    onChanged: (val) {
                      setState(() => _hasAttachment = val);
                      _performSearch(_ctrl.text);
                    },
                    dense: true,
                  ),
                  // Clear filters
                  if (_notebookFilter != null || _tagFilter != null || _dateFrom != null || _dateTo != null || _hasAttachment == true)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.clear_all),
                        label: const Text('Hapus semua filter'),
                        onPressed: _clearAdvancedFilters,
                      ),
                    ),
                ],
              ),
            ),
          // Results
          Expanded(
            child: p.query.isEmpty && _ctrl.text.isEmpty
                ? const EmptyState(
                    icon: Icons.search,
                    title: 'Ketik untuk mencari',
                    subtitle: 'Cari di judul & isi catatan',
                  )
                : p.notes.isEmpty
                    ? const EmptyState(icon: Icons.search_off, title: 'Tidak ditemukan')
                    : ListView.builder(
                        itemCount: p.notes.length,
                        itemBuilder: (_, i) {
                          final n = p.notes[i];
                          // Client-side filter for date/attachment
                          if (!_matchesAdvancedFilters(n)) return const SizedBox.shrink();
                          return NoteCard(
                            snippet: p.getSnippet(n.id),
                            note: n,
                            onTap: () => _openNote(n),
                            onLongPress: () {},
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
