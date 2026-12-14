import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:news_app/models/articles.dart';
import 'package:news_app/models/news.dart';
import 'package:news_app/models/source.dart';

import '../fixtures/news_fixtures.dart';

void main() {
  group('Source model', () {
    test('parses valid map and round-trips toMap/toJson', () {
      final source = Source.fromMap(<String, dynamic>{
        'id': 'bbc-news',
        'name': 'BBC News',
      });

      expect(source.id, 'bbc-news');
      expect(source.name, 'BBC News');
      expect(source.toMap(), <String, dynamic>{
        'id': 'bbc-news',
        'name': 'BBC News',
      });

      final roundTripped = Source.fromJson(source.toJson());
      expect(roundTripped.id, 'bbc-news');
      expect(roundTripped.name, 'BBC News');
    });

    test('handles null id gracefully', () {
      final source = Source.fromMap(<String, dynamic>{
        'id': null,
        'name': 'Independent Outlet',
      });

      expect(source.id, isNull);
      expect(source.name, 'Independent Outlet');
    });

    test('documents bug: throws TypeError when name is null or missing', () {
      expect(
        () => Source.fromMap(<String, dynamic>{'id': 'x', 'name': null}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Source.fromMap(<String, dynamic>{'id': 'x'}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Article model', () {
    test('parses complete article JSON and preserves all fields', () {
      final decoded =
          json.decode(sampleNewsResponseJson) as Map<String, dynamic>;
      final firstArticleMap =
          (decoded['articles'] as List<dynamic>).first as Map<String, dynamic>;

      final article = Article.fromMap(firstArticleMap);

      expect(article.source.id, 'tech-daily');
      expect(article.source.name, 'Tech Daily');
      expect(article.author, 'Jane Doe');
      expect(article.title, 'Flutter Testing Deep Dive');
      expect(
        article.description,
        'A comprehensive look at deterministic widget and unit tests.',
      );
      expect(article.url, 'https://example.com/articles/flutter-testing');
      expect(
        article.urlToImage,
        'https://example.com/images/flutter-testing.png',
      );
      expect(article.publishedAt, '2026-12-14T15:45:00Z');
      expect(article.content, 'Full article body content for testing purposes.');
    });

    test('applies fallback defaults for nullable fields (documents typos & empty date)', () {
      final decoded =
          json.decode(sampleNewsResponseJson) as Map<String, dynamic>;
      final secondArticleMap =
          (decoded['articles'] as List<dynamic>)[1] as Map<String, dynamic>;

      final article = Article.fromMap(secondArticleMap);

      expect(article.source.id, isNull);
      expect(article.source.name, 'World Wire');
      expect(article.author, 'no author');
      // Documented typo in lib/models/articles.dart:47 ('mo description').
      expect(article.description, 'mo description');
      // Documented external fallback image URL in lib/models/articles.dart:51.
      expect(article.urlToImage, startsWith('https://'));
      // Documented bug trigger: defaults to '', which causes RangeError in
      // ArticleCard/DetailsScreen when calling publishedAt.substring(0, 10).
      expect(article.publishedAt, '');
      expect(article.content, 'no content');
    });

    test('preserves empty string values instead of applying fallbacks', () {
      final article = Article.fromMap(<String, dynamic>{
        'source': <String, dynamic>{'id': null, 'name': 'Wire'},
        'author': '',
        'title': 'Empty Optionals',
        'description': '',
        'url': 'https://example.com/empty',
        'urlToImage': '',
        'publishedAt': '',
        'content': '',
      });

      expect(article.author, '');
      expect(article.description, '');
      expect(article.urlToImage, '');
      expect(article.publishedAt, '');
      expect(article.content, '');
    });

    test('round-trips toMap/fromMap and toJson/fromJson', () {
      final original = Article(
        source: Source(id: 'src-1', name: 'Source One'),
        author: 'Alex Smith',
        title: 'Round Trip Title',
        description: 'Round trip description.',
        url: 'https://example.com/round-trip',
        urlToImage: 'https://example.com/img.png',
        publishedAt: '2026-12-14T08:00:00Z',
        content: 'Body text',
      );

      final fromJson = Article.fromJson(original.toJson());
      expect(fromJson.source.id, original.source.id);
      expect(fromJson.source.name, original.source.name);
      expect(fromJson.author, original.author);
      expect(fromJson.title, original.title);
      expect(fromJson.description, original.description);
      expect(fromJson.url, original.url);
      expect(fromJson.urlToImage, original.urlToImage);
      expect(fromJson.publishedAt, original.publishedAt);
      expect(fromJson.content, original.content);
    });

    test('documents bug: throws TypeError when required fields are null', () {
      final base = <String, dynamic>{
        'source': <String, dynamic>{'id': null, 'name': 'Wire'},
        'author': 'Author',
        'title': 'Title',
        'description': 'Desc',
        'url': 'https://example.com',
        'urlToImage': 'https://example.com/i.png',
        'publishedAt': '2026-12-14T00:00:00Z',
        'content': 'Content',
      };

      expect(
        () => Article.fromMap(<String, dynamic>{...base, 'title': null}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Article.fromMap(<String, dynamic>{...base, 'url': null}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Article.fromMap(<String, dynamic>{...base, 'source': null}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('News model', () {
    test('parses full NewsAPI v2 fixture JSON', () {
      final news = News.fromJson(sampleNewsResponseJson);

      expect(news.status, 'ok');
      expect(news.totalResults, 2);
      expect(news.articles, hasLength(2));
      expect(news.articles[0].title, 'Flutter Testing Deep Dive');
      expect(news.articles[1].title, 'Minimal Headline Without Optional Metadata');
    });

    test('parses empty articles fixture and round-trips toJson', () {
      final news = News.fromJson(emptyNewsResponseJson);

      expect(news.status, 'ok');
      expect(news.totalResults, 0);
      expect(news.articles, isEmpty);

      final roundTripped = News.fromJson(news.toJson());
      expect(roundTripped.status, 'ok');
      expect(roundTripped.totalResults, 0);
      expect(roundTripped.articles, isEmpty);
    });

    test('documents bug: NewsAPI error envelope throws TypeError', () {
      expect(
        () => News.fromJson(errorEnvelopeJson),
        throwsA(isA<TypeError>()),
      );
    });

    test('documents bug: one malformed article aborts parsing the whole list', () {
      expect(
        () => News.fromJson(malformedArticleListJson),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
