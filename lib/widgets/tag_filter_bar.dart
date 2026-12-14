import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/tag.dart';
import '../providers/tag_provider.dart';
import '../providers/note_provider.dart';

/// Horizontal scrollable tag filter chips for home screen
class TagFilterBar extends StatelessWidget {
  final String? selectedTagId;
  final Function(String?) onTagSelected;

  const TagFilterBar({
    super.key,
    required this.selectedTagId,
    required this.onTagSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<TagProvider>(
      builder: (context, tagProvider, _) {
        if (tagProvider.tags.isEmpty) {
          return const SizedBox.shrink();
        }

        final scheme = Theme.of(context).colorScheme;

        return SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              // "Semua" chip
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: const Text('Semua'),
                  selected: selectedTagId == null,
                  onSelected: (_) => onTagSelected(null),
                  selectedColor: scheme.primaryContainer,
                  labelStyle: TextStyle(
                    color: selectedTagId == null
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                  avatar: selectedTagId == null
                      ? Icon(Icons.label_outline, size: 16, color: scheme.primary)
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: selectedTagId == null
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                ),
              ),
              // Tag chips
              ...tagProvider.tags.map((tag) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(tag.name),
                    selected: selectedTagId == tag.id,
                    onSelected: (_) => onTagSelected(tag.id),
                    selectedColor: Color(tag.color).withOpacity(0.25),
                    labelStyle: TextStyle(
                      color: selectedTagId == tag.id
                          ? Color(tag.color)
                          : scheme.onSurface,
                      fontWeight: selectedTagId == tag.id
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    avatar: selectedTagId == tag.id
                        ? Icon(Icons.label, size: 16, color: Color(tag.color))
                        : Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Color(tag.color),
                              shape: BoxShape.circle,
                            ),
                          ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: selectedTagId == tag.id
                            ? Color(tag.color)
                            : scheme.outlineVariant,
                      ),
                    ),
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}