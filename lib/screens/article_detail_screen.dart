import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/article_model.dart';

class ArticleDetailScreen extends StatefulWidget {
  final Article article;

  const ArticleDetailScreen({super.key, required this.article});

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  bool _isBookmarked = false;

  @override
  void initState() {
    super.initState();
    _loadBookmarkStatus();
  }

  Future<void> _loadBookmarkStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final bookmarks = prefs.getStringList('bookmarked_articles') ?? [];
    if (!mounted) return;
    setState(() {
      _isBookmarked = bookmarks.contains(widget.article.id);
    });
  }

  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final bookmarks = prefs.getStringList('bookmarked_articles') ?? [];
    if (!mounted) return;

    setState(() {
      _isBookmarked = !_isBookmarked;
    });

    if (_isBookmarked) {
      if (!bookmarks.contains(widget.article.id)) {
        bookmarks.add(widget.article.id);
      }
    } else {
      bookmarks.remove(widget.article.id);
    }

    await prefs.setStringList('bookmarked_articles', bookmarks);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryColor = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Article'),
        actions: [
          IconButton(
            icon: Icon(_isBookmarked ? Icons.bookmark : Icons.bookmark_border),
            color: _isBookmarked ? theme.colorScheme.secondary : null,
            onPressed: _toggleBookmark,
          ),
          IconButton(
            icon: const Icon(Icons.copy_outlined),
            tooltip: 'Copy article',
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: '${widget.article.title}\n\n${widget.article.content}',
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Article copied.')),
                );
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Article Title
                  Text(
                    widget.article.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Article Metadata
                  Row(
                    children: [
                      Icon(Icons.person, size: 16, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        widget.article.author,
                        style: TextStyle(fontSize: 14, color: secondaryColor),
                      ),
                      const SizedBox(width: 16),
                      Icon(Icons.access_time, size: 16, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        widget.article.readTime,
                        style: TextStyle(fontSize: 14, color: secondaryColor),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Publish Date
                  Text(
                    'Published ${widget.article.publishDate.toString().split(' ')[0]}',
                    style: TextStyle(fontSize: 12, color: secondaryColor),
                  ),

                  const SizedBox(height: 24),

                  // Article Content
                  Text(
                    widget.article.content,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                  ),

                  const SizedBox(height: 32),

                  // Tags
                  if (widget.article.tags.isNotEmpty) ...[
                    Text(
                      'Tags:',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: widget.article.tags
                          .map(
                            (tag) => Chip(
                              label: Text(tag),
                              backgroundColor: theme.colorScheme.primary
                                  .withValues(alpha: 0.12),
                            ),
                          )
                          .toList(),
                    ),
                  ],

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
