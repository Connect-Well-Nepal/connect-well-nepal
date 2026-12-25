import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/article_service.dart';
import '../widgets/article_card.dart';
import 'ai_assistant_screen.dart';
import 'article_detail_screen.dart';
import 'category_screen.dart';

/// ResourcesScreen - Health education, self-care breathing exercise, and Sathi guide entry
class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({super.key});

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ArticleService _articleService = ArticleService();
  String _searchQuery = '';
  bool _savedOnly = false;
  final Set<String> _bookmarkedArticleIds = {};

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bookmarks = prefs.getStringList('bookmarked_articles') ?? [];
      if (mounted) {
        setState(() {
          _bookmarkedArticleIds
            ..clear()
            ..addAll(bookmarks);
        });
      }
    } catch (e) {
      debugPrint('Error loading bookmarks: $e');
    }
  }

  Future<void> _saveBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'bookmarked_articles',
        _bookmarkedArticleIds.toList(),
      );
    } catch (e) {
      debugPrint('Error saving bookmarks: $e');
    }
  }

  void _toggleBookmark(String articleId) {
    if (!mounted) return;
    setState(() {
      if (_bookmarkedArticleIds.contains(articleId)) {
        _bookmarkedArticleIds.remove(articleId);
      } else {
        _bookmarkedArticleIds.add(articleId);
      }
    });
    _saveBookmarks();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filteredArticles = _articleService
        .searchArticles(_searchQuery)
        .where(
          (article) =>
              !_savedOnly || _bookmarkedArticleIds.contains(article.id),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Health library & self-care',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Free guides, breathing exercises, and navigation help.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 18),

        // Interactive guided breathing card
        const _BreathingExerciseCard(),
        const SizedBox(height: 16),

        // Quick launch card for ConnectWell Sathi
        Card(
          elevation: 0,
          color: colors.primaryContainer.withValues(alpha: 0.45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: Icon(Icons.auto_awesome_outlined, color: colors.primary),
            title: const Text(
              'ConnectWell Sathi',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Ask how to book, find nearby clinics, or reach urgent help',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AIAssistantScreen()),
            ),
          ),
        ),
        const SizedBox(height: 22),

        // Search bar
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Search articles, topics, or tags...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
            filled: true,
            fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.55),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('All guides'),
              selected: !_savedOnly,
              onSelected: (_) => setState(() => _savedOnly = false),
            ),
            FilterChip(
              label: Text('Saved (${_bookmarkedArticleIds.length})'),
              selected: _savedOnly,
              onSelected: (_) => setState(() => _savedOnly = true),
            ),
          ],
        ),
        const SizedBox(height: 22),

        if (_searchQuery.trim().isEmpty && !_savedOnly) ...[
          Text(
            'Categories',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildCategoryCard(
            context,
            icon: Icons.favorite_outline,
            title: 'Heart Health',
            color: const Color(0xFFAE173B),
          ),
          _buildCategoryCard(
            context,
            icon: Icons.psychology_outlined,
            title: 'Mental Wellness',
            color: const Color(0xFF165D4B),
          ),
          _buildCategoryCard(
            context,
            icon: Icons.restaurant_outlined,
            title: 'Nutrition',
            color: const Color(0xFF2B6CB0),
          ),
          _buildCategoryCard(
            context,
            icon: Icons.fitness_center_outlined,
            title: 'Fitness & Exercise',
            color: const Color(0xFF9C4221),
          ),
          _buildCategoryCard(
            context,
            icon: Icons.vaccines_outlined,
            title: 'Vaccinations',
            color: const Color(0xFF1A2F5A),
          ),
          _buildCategoryCard(
            context,
            icon: Icons.masks_outlined,
            title: 'COVID-19 Info',
            color: const Color(0xFF4A5568),
          ),
          const SizedBox(height: 20),
        ],

        Text(
          _savedOnly
              ? 'Saved Articles'
              : (_searchQuery.trim().isEmpty
                    ? 'Featured Articles'
                    : 'Search Results'),
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        ...filteredArticles.map(
          (article) => ArticleCard(
            article: article,
            isBookmarked: _bookmarkedArticleIds.contains(article.id),
            onBookmarkToggle: () => _toggleBookmark(article.id),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ArticleDetailScreen(article: article),
                ),
              );
              await _loadBookmarks();
            },
          ),
        ),

        if (filteredArticles.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                _savedOnly
                    ? 'No saved articles yet. Tap the bookmark icon on any guide to save it.'
                    : 'No health articles found.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCategoryCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = isDark ? Color.lerp(color, Colors.white, 0.45)! : color;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: tint),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 15),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CategoryScreen(category: title),
            ),
          );
          await _loadBookmarks();
        },
      ),
    );
  }
}

class _BreathingExerciseCard extends StatefulWidget {
  const _BreathingExerciseCard();

  @override
  State<_BreathingExerciseCard> createState() => _BreathingExerciseCardState();
}

class _BreathingExerciseCardState extends State<_BreathingExerciseCard> {
  static const _patterns = {
    'box': (
      name: 'Box (4-4-4-4)',
      phases: [
        ('Breathe in', 4),
        ('Hold', 4),
        ('Breathe out', 4),
        ('Pause', 4),
      ],
    ),
    'calm': (
      name: 'Calming (4-7-8)',
      phases: [('Breathe in', 4), ('Hold', 7), ('Breathe out', 8)],
    ),
  };

  String _mode = 'box';
  bool _running = false;
  int _phaseIndex = 0;
  int _secondsLeft = 4;
  int _cycles = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final phases = _patterns[_mode]!.phases;
      setState(() {
        _secondsLeft -= 1;
        if (_secondsLeft <= 0) {
          _phaseIndex = (_phaseIndex + 1) % phases.length;
          if (_phaseIndex == 0) _cycles += 1;
          _secondsLeft = phases[_phaseIndex].$2;
        }
      });
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _phaseIndex = 0;
      _cycles = 0;
      _secondsLeft = _patterns[_mode]!.phases.first.$2;
    });
  }

  void _selectMode(String mode) {
    _timer?.cancel();
    setState(() {
      _mode = mode;
      _running = false;
      _phaseIndex = 0;
      _cycles = 0;
      _secondsLeft = _patterns[mode]!.phases.first.$2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final phase = _patterns[_mode]!.phases[_phaseIndex];
    final expanding = _running && _phaseIndex == 0;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Guided breathing',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  'Cycles: $_cycles',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in _patterns.entries)
                  ChoiceChip(
                    label: Text(entry.value.name),
                    selected: _mode == entry.key,
                    onSelected: (_) => _selectMode(entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 900),
                  width: expanding ? 64 : 52,
                  height: expanding ? 64 : 52,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFF165D4B),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$_secondsLeft',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _running ? phase.$1 : 'Ready when you are',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Supports calm and focus. Not a substitute for clinical care.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: _toggle,
                  child: Text(_running ? 'Pause' : 'Start'),
                ),
                OutlinedButton(onPressed: _reset, child: const Text('Reset')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
