part of '../study_canvas_screen.dart';

class _PageOutlineSheet extends StatefulWidget {
  const _PageOutlineSheet({
    required this.doc,
    required this.activePageIndex,
    required this.smartInvert,
    required this.onSelectPage,
    required this.onToggleBookmark,
    required this.onDuplicatePage,
    required this.onDeletePage,
    required this.onReorderPage,
    required this.onAddPage,
    required this.onImportPdf,
    required this.onOpenPaperSettings,
  });

  final StudyDocument doc;
  final int activePageIndex;
  final bool smartInvert;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<int> onToggleBookmark;
  final ValueChanged<int> onDuplicatePage;
  final ValueChanged<int> onDeletePage;
  final void Function(int oldIndex, int newIndex) onReorderPage;
  final VoidCallback onAddPage;
  final VoidCallback onImportPdf;
  final VoidCallback onOpenPaperSettings;

  @override
  State<_PageOutlineSheet> createState() => _PageOutlineSheetState();
}

class _PageOutlineSheetState extends State<_PageOutlineSheet> {
  String _filter = 'all'; // 'all' | 'bookmarked'

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final pages = widget.doc.pages;
    final bookmarkedCount = pages.where((p) => p.isBookmarked).length;
    final visibleIndices = <int>[
      for (int i = 0; i < pages.length; i++)
        if (_filter == 'all' || pages[i].isBookmarked) i,
    ];

    return FinanceModalSheet(
      title: 'Page Outline & Bookmarks',
      titleLeading: Icon(LucideIcons.panelLeft, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Import PDF',
              icon: LucideIcons.fileUp,
              isPrimary: false,
              onPressed: widget.onImportPdf,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Add Page',
              icon: LucideIcons.plus,
              onPressed: () {
                widget.onAddPage();
                setState(() {});
              },
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.doc.sourcePdfName != null &&
              widget.doc.sourcePdfName!.isNotEmpty) ...[
            FinanceGlassCard(
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              borderColor: c.cyan.withValues(alpha: 0.35),
              child: Row(
                children: [
                  Icon(LucideIcons.fileText, size: 15, color: c.cyan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.doc.sourcePdfName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: BoardPillTabs(
                  activeId: _filter,
                  onSelected: (id) => setState(() => _filter = id),
                  items: [
                    BoardPillTabItem(
                      id: 'all',
                      label: 'All Pages',
                      badge: pages.length,
                      icon: LucideIcons.layers,
                    ),
                    BoardPillTabItem(
                      id: 'bookmarked',
                      label: 'Bookmarked Only',
                      badge: bookmarkedCount,
                      icon: LucideIcons.star,
                      activeColor: c.amber,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              TdPressable(
                onTap: widget.onOpenPaperSettings,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.contrast, size: 13, color: c.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Paper',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (visibleIndices.isEmpty)
            AstryxInsetSurface(
              padding: const EdgeInsets.all(18),
              child: Center(
                child: Text(
                  'No bookmarked pages yet. Tap the star or bookmark icon on any page to pin it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
              ),
            )
          else if (_filter == 'all' && pages.length > 1)
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: pages.length,
              onReorder: (oldIndex, newIndex) {
                widget.onReorderPage(oldIndex, newIndex);
                setState(() {});
              },
              itemBuilder: (context, idx) {
                return Padding(
                  key: ValueKey('outline-page-${pages[idx].id}'),
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: idx,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(
                            LucideIcons.gripVertical,
                            size: 16,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _buildOutlinePageCard(
                          c: c,
                          idx: idx,
                          page: pages[idx],
                          isActive: idx == widget.activePageIndex,
                          canDelete: pages.length > 1,
                        ),
                      ),
                    ],
                  ),
                );
              },
            )
          else
            for (final idx in visibleIndices) ...[
              _buildOutlinePageCard(
                c: c,
                idx: idx,
                page: pages[idx],
                isActive: idx == widget.activePageIndex,
                canDelete: pages.length > 1,
              ),
              const SizedBox(height: 9),
            ],
        ],
      ),
    );
  }

  Widget _buildOutlinePageCard({
    required FinanceColors c,
    required int idx,
    required StudyPage page,
    required bool isActive,
    required bool canDelete,
  }) {
    final title = (page.outlineTitle != null && page.outlineTitle!.trim().isNotEmpty)
        ? page.outlineTitle!.trim()
        : (page.pdfPageNumber != null
            ? 'PDF Page ${page.pdfPageNumber}'
            : 'Page ${idx + 1}');

    return TdPressable(
      onTap: () => widget.onSelectPage(idx),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive ? c.accentSoft : c.bgSecondary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? c.accent.withValues(alpha: 0.6) : c.borderButton,
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Live miniature page preview thumbnail (paper + PDF/images + strokes + text)
            Container(
              width: 52,
              height: 68,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isActive ? c.accent : c.borderButtonHover,
                  width: isActive ? 1.5 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: page.width,
                      height: page.height,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: PaperPatternPainter(
                                invert: widget.smartInvert,
                                backgroundColor: page.paperColor,
                                pattern: page.paperPattern,
                                preview: true,
                              ),
                            ),
                          ),
                          for (final img in page.images)
                            Positioned(
                              left: img.x,
                              top: img.y,
                              width: img.width,
                              height: img.height,
                              child: StudyImageLayer(
                                urlOrBase64: img.urlOrBase64,
                                smartInvert: widget.smartInvert,
                                fit: BoxFit.contain,
                              ),
                            ),
                          if (page.strokes.isNotEmpty)
                            Positioned.fill(
                              child: CustomPaint(
                                painter: StudyCanvasPainter(
                                  invert: widget.smartInvert || isDarkPaperColor(page.paperColor),
                                  strokes: page.strokes,
                                  laserStrokes: const [],
                                  currentStroke: null,
                                  detectedShapePreview: null,
                                  lassoPath: null,
                                  selectedStrokeIds: const {},
                                  accentColor: c.accent,
                                  pageIndex: idx,
                                  totalPages: widget.doc.pages.length,
                                  showPageIndicator: false,
                                ),
                              ),
                            ),
                          for (final box in page.textBoxes)
                            Positioned(
                              left: box.x,
                              top: box.y,
                              width: box.width,
                              child: Text(
                                box.text,
                                maxLines: 4,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: box.fontSize,
                                  fontWeight: box.isBold
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: Color(box.colorValue)
                                      .withSaberInversion(widget.smartInvert),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4.5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${idx + 1}',
                        style: FinanceTypography.mono(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (page.isBookmarked)
                    Positioned(
                      left: 3,
                      top: 3,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          LucideIcons.star,
                          size: 9,
                          color: c.amber,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FinanceTypography.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isActive ? c.accent : c.textPrimary,
                          ),
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: c.accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${page.paperPattern.label} · ${page.strokes.length} strokes · ${page.comments.length} pins',
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: page.isBookmarked ? 'Remove Bookmark' : 'Bookmark Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.star,
                size: 16,
                color: page.isBookmarked ? c.amber : c.textTertiary,
              ),
              onPressed: () {
                widget.onToggleBookmark(idx);
                setState(() {});
              },
            ),
            IconButton(
              tooltip: 'Duplicate Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.copyPlus, size: 16, color: c.cyan),
              onPressed: () {
                widget.onDuplicatePage(idx);
                setState(() {});
              },
            ),
            IconButton(
              tooltip: 'Delete Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.trash2,
                size: 16,
                color: canDelete ? c.rose : c.textTertiary.withValues(alpha: 0.35),
              ),
              onPressed: canDelete
                  ? () {
                      widget.onDeletePage(idx);
                      setState(() {});
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

