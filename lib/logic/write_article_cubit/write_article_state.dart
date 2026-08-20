part of 'write_article_cubit.dart';

class WriteArticleState extends Equatable {
  final String title;
  final String content;
  final String imageLink;
  final String excerpt;
  final bool isSensitive;
  final bool isPremium;
  final Set<String> keywords;
  final bool isDraft;
  final List<Map<String, String>> imetas;

  const WriteArticleState({
    required this.title,
    required this.content,
    required this.imageLink,
    required this.excerpt,
    required this.isSensitive,
    required this.isPremium,
    required this.keywords,
    required this.isDraft,
    required this.imetas,
  });

  @override
  List<Object> get props => [
    title,
    content,
    imageLink,
    excerpt,
    isSensitive,
    isPremium,
    keywords,
    isDraft,
    imetas,
  ];

  WriteArticleState copyWith({
    String? title,
    String? content,
    String? imageLink,
    String? excerpt,
    bool? isSensitive,
    bool? isPremium,
    Set<String>? keywords,
    bool? isDraft,
    List<Map<String, String>>? imetas,
  }) {
    return WriteArticleState(
      title: title ?? this.title,
      content: content ?? this.content,
      imageLink: imageLink ?? this.imageLink,
      excerpt: excerpt ?? this.excerpt,
      isSensitive: isSensitive ?? this.isSensitive,
      isPremium: isPremium ?? this.isPremium,
      keywords: keywords ?? this.keywords,
      isDraft: isDraft ?? this.isDraft,
      imetas: imetas ?? this.imetas,
    );
  }
}
