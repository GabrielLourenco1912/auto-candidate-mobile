import 'package:flutter/material.dart';

import '../api/models.dart';
import 'components.dart';

class PagedFeedController<T> extends ChangeNotifier {
  PagedFeedController(this.fetch);

  final Future<ApiPage<T>> Function(int page) fetch;
  final List<T> _items = [];
  ApiPage<T>? _page;
  var _revision = 0;
  var _disposed = false;
  bool loading = false;
  Object? error;

  List<T> get items => List.unmodifiable(_items);
  int? get total => _page?.total;
  bool get hasMore => _page?.hasMore ?? false;

  Future<void> refresh({bool clear = false}) async {
    if (clear) {
      _page = null;
      _items.clear();
    }
    await _load(0);
  }

  Future<void> loadMore() async {
    if (loading || !hasMore) return;
    await _load(_page!.page + 1);
  }

  Future<void> _load(int page) async {
    final revision = ++_revision;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final response = await fetch(page);
      if (_disposed || _revision != revision) return;
      if (page == 0) _items.clear();
      _items.addAll(response.items);
      _page = response;
    } catch (problem) {
      if (_disposed || _revision != revision) return;
      error = problem;
    } finally {
      if (!_disposed && _revision == revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class PagedFeed<T> extends StatelessWidget {
  const PagedFeed({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.empty,
    this.header,
    this.columns = false,
  });

  final PagedFeedController<T> controller;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Widget empty;
  final Widget Function(int? total)? header;
  final bool columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columnCount = columns && constraints.maxWidth >= 770 ? 2 : 1;
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: columns ? 1080 : 680),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final items = controller.items;
              final failure = controller.error;
              final loading = controller.loading;
              return RefreshIndicator(
                onRefresh: controller.refresh,
                child: CustomScrollView(
                  primary: false,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      sliver: SliverList.list(
                        children: [
                          if (header != null) ...[
                            header!(controller.total),
                            if (items.isEmpty && !loading)
                              const SizedBox(height: 14),
                          ],
                          if (items.isEmpty && failure != null)
                            FailureNotice(
                              error: failure,
                              onRetry: controller.refresh,
                            ),
                          if (items.isEmpty && failure == null && !loading)
                            empty,
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.builder(
                        itemCount: (items.length / columnCount).ceil(),
                        itemBuilder: (context, row) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: columnCount == 1
                              ? itemBuilder(context, items[row], row)
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: itemBuilder(
                                        context,
                                        items[row * 2],
                                        row * 2,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: row * 2 + 1 < items.length
                                          ? itemBuilder(
                                              context,
                                              items[row * 2 + 1],
                                              row * 2 + 1,
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    SliverSafeArea(
                      top: false,
                      sliver: SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          child: loading
                              ? const Loading()
                              : items.isNotEmpty && failure != null
                              ? FailureNotice(
                                  error: failure,
                                  onRetry: controller.refresh,
                                )
                              : controller.hasMore
                              ? OutlinedButton(
                                  onPressed: controller.loadMore,
                                  child: const Text('Carregar mais'),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
