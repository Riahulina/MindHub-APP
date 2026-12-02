import '../../core/api_client.dart';
import 'portfolio_models.dart';

class PortfolioRepository {
  PortfolioRepository(this._api);

  final ApiClient _api;

  List<Map<String, dynamic>> _list(dynamic data) =>
      ((data as Map)['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<List<PortfolioItem>> mine() async {
    final res = await _api.dio.get('/portfolio');
    return _list(res.data).map(PortfolioItem.fromJson).toList();
  }

  Future<List<PortfolioItem>> recommendations() async {
    final res = await _api.dio.get('/portfolio/recommendations');
    return _list(res.data).map(PortfolioItem.fromJson).toList();
  }

  Future<List<BadgeInfo>> badges() async {
    final res = await _api.dio.get('/portfolio/badges');
    return _list(res.data).map(BadgeInfo.fromJson).toList();
  }

  Future<void> add(PortfolioItem i) =>
      _api.dio.post('/portfolio/entries', data: {'source': i.source, 'source_id': i.sourceId});

  Future<void> setPublic(int entryId, bool v) =>
      _api.dio.patch('/portfolio/entries/$entryId', data: {'is_public': v});

  Future<void> remove(int entryId) => _api.dio.delete('/portfolio/entries/$entryId');
}
