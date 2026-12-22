import '../network/api_exception.dart';
import '../../models/page_result.dart';

Future<List<T>> fetchAllPages<T>(
  Future<PageResult<T>> Function(int page) fetch, {
  int maxPages = 200,
}) async {
  final items = <T>[];
  var page = 1;
  while (true) {
    final result = await fetch(page);
    items.addAll(result.items);
    if (!result.hasNext) return items;
    if (page >= maxPages) {
      throw const ApiException(
        'Trop de données à charger. Affinez la recherche.',
        type: ApiErrorType.server,
      );
    }
    page += 1;
  }
}
