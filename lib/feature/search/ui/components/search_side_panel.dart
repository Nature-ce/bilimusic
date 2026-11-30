import 'package:bilimusic/common/components/bottom_page_spacer.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/feature/search/domain/hot_search_item.dart';
import 'package:bilimusic/feature/search/logic/hot_search_controller.dart';
import 'package:bilimusic/feature/search/ui/components/highlight_text.dart';
import 'package:bilimusic/feature/search/ui/components/search_input_area.dart';
import 'package:bilimusic/feature/search/ui/components/search_wide_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 宽屏搜索页右侧列：输入中显示联想词，其余时间显示搜索历史与热搜。
class SearchSidePanel extends ConsumerWidget {
  const SearchSidePanel({
    super.key,
    required this.query,
    required this.recentKeywords,
    required this.suggestions,
    required this.isLoadingSuggestions,
    required this.showSuggestions,
    required this.onClearHistory,
    required this.onSelectKeyword,
  });

  final String query;
  final List<String> recentKeywords;
  final List<String> suggestions;
  final bool isLoadingSuggestions;
  final bool showSuggestions;
  final VoidCallback onClearHistory;
  final ValueChanged<String> onSelectKeyword;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<HotSearchItem> hotItems = ref.watch(hotSearchProvider);
    final bool hasHistory = recentKeywords.isNotEmpty;
    final bool hasHot = hotItems.isNotEmpty;

    final Widget panel;
    if (showSuggestions) {
      panel = _SuggestionGlassPanel(
        query: query,
        suggestions: suggestions,
        isLoadingSuggestions: isLoadingSuggestions,
        onSelectSuggestion: onSelectKeyword,
      );
    } else if (!hasHistory && !hasHot) {
      panel = const _EmptyGlassPanel();
    } else {
      panel = SearchPanel(
        glass: true,
        recentKeywords: recentKeywords,
        onClearHistory: onClearHistory,
        onSelectKeyword: onSelectKeyword,
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: bottomPageInset(context) + AppSpacing.lg,
      ),
      child: panel,
    );
  }
}

class _EmptyGlassPanel extends StatelessWidget {
  const _EmptyGlassPanel();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return SearchGlassPanel(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('搜索历史', style: AppTextStyles.sectionTitle(theme)),
          const SizedBox(height: AppSpacing.md),
          Text('暂无搜索历史', style: AppTextStyles.meta(theme)),
        ],
      ),
    );
  }
}

class _SuggestionGlassPanel extends StatelessWidget {
  const _SuggestionGlassPanel({
    required this.query,
    required this.suggestions,
    required this.isLoadingSuggestions,
    required this.onSelectSuggestion,
  });

  final String query;
  final List<String> suggestions;
  final bool isLoadingSuggestions;
  final ValueChanged<String> onSelectSuggestion;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return SearchGlassPanel(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('搜索建议', style: AppTextStyles.sectionTitle(theme)),
          const SizedBox(height: AppSpacing.sm),
          if (isLoadingSuggestions && suggestions.isEmpty)
            const _SuggestionLoadingRow()
          else if (suggestions.isEmpty)
            Text('继续输入以获取联想词', style: AppTextStyles.meta(theme))
          else
            for (final String suggestion in suggestions)
              _SuggestionTile(
                query: query,
                suggestion: suggestion,
                onTap: onSelectSuggestion,
              ),
        ],
      ),
    );
  }
}

class _SuggestionLoadingRow extends StatelessWidget {
  const _SuggestionLoadingRow();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '正在获取联想词',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.query,
    required this.suggestion,
    required this.onTap,
  });

  final String query;
  final String suggestion;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final TextStyle baseStyle =
        theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 13);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onTap(suggestion),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.search_rounded,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: HighlightText(
                  text: suggestion,
                  highlight: query,
                  normalStyle: baseStyle.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  highlightStyle: baseStyle.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
