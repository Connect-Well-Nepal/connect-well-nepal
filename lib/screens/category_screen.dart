import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/article_service.dart';
import '../widgets/article_card.dart';
import 'article_detail_screen.dart';

class CategoryScreen extends StatefulWidget {
  final String category;

  const CategoryScreen({super.key, required this.category});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ArticleService _articleService = ArticleService();
  String _searchQuery = "";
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
    final prefs = await SharedPreferences.getInstance();
    final bookmarks = prefs.getStringList('bookmarked_articles') ?? [];
    if (!mounted) return;
    setState(() {
      _bookmarkedArticleIds
        ..clear()
        ..addAll(bookmarks);
    });
  }

  Future<void> _saveBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('bookmarked_articles', _bookmarkedArticleIds.toList());
  }

  void _toggleBookmark(String articleId) {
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
    final categoryArticles = _articleService.getArticlesByCategory(widget.category);

    final query = _searchQuery.trim().toLowerCase();
    final filteredArticles = categoryArticles.where((article) {
      if (query.isEmpty) return true;
      return article.title.toLowerCase().contains(query) ||
          article.content.toLowerCase().contains(query) ||
          article.tags.any((t) => t.toLowerCase().contains(query));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search in ${widget.category}...',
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
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '${filteredArticles.length} article${filteredArticles.length != 1 ? 's' : ''} found',
              style: TextStyle(
                fontSize: 14,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),

          const SizedBox(height: 16),

          Expanded(
            child: filteredArticles.isEmpty
                ? const Center(
                    child: Text('No articles found in this category.'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredArticles.length,
                    itemBuilder: (context, index) {
                      final article = filteredArticles[index];
                      return ArticleCard(
                        article: article,
                        isBookmarked: _bookmarkedArticleIds.contains(article.id),
                        onBookmarkToggle: () => _toggleBookmark(article.id),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ArticleDetailScreen(article: article),
                            ),
                          );
                          await _loadBookmarks();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}