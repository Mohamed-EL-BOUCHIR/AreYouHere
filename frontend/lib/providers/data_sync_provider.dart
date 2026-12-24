import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/justification.dart';

/// Broadcasts data-change events across indexed tabs and pushed routes so
/// every screen updates its UI state immediately without manual page reloads.
///
/// Exposes a static [instance] singleton so mutations trigger UI updates even
/// across Flutter Hot Reloads where `main()` was not re-executed.
class DataSyncProvider extends ChangeNotifier {
  static final DataSyncProvider instance = DataSyncProvider();

  int _version = 0;
  final Map<int, Justification> _justificationOverrides = {};

  int get version => _version;

  void cacheJustification(Justification item) {
    _justificationOverrides[item.id] = item;
    notifyDataChanged();
  }

  Justification? cachedJustification(int id) => _justificationOverrides[id];

  void clearJustificationCache() {
    _justificationOverrides.clear();
  }

  void notifyDataChanged() {
    _version++;
    notifyListeners();
  }
}

/// Mixin for StatefulWidget states that automatically re-fetch whenever any
/// backend mutation succeeds or the user switches tabs.
mixin AutoRefreshMixin<T extends StatefulWidget> on State<T> {
  DataSyncProvider? _providerRef;
  bool _listeningToSingleton = false;
  int _lastSeenSingletonVersion = 0;
  int _lastSeenProviderVersion = 0;

  /// Override in each screen to re-trigger its data load (`_refresh()`).
  void onDataSync();

  @override
  void initState() {
    super.initState();
    _lastSeenSingletonVersion = DataSyncProvider.instance.version;
    DataSyncProvider.instance.addListener(_handleSingletonSync);
    _listeningToSingleton = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = Provider.of<DataSyncProvider?>(context, listen: false);
    if (provider != null && !identical(provider, DataSyncProvider.instance)) {
      if (!identical(provider, _providerRef)) {
        _providerRef?.removeListener(_handleProviderSync);
        _providerRef = provider;
        _lastSeenProviderVersion = provider.version;
        _providerRef?.addListener(_handleProviderSync);
      }
    }
  }

  void _handleSingletonSync() {
    if (!mounted) return;
    final current = DataSyncProvider.instance.version;
    if (current != _lastSeenSingletonVersion) {
      _lastSeenSingletonVersion = current;
      onDataSync();
    }
  }

  void _handleProviderSync() {
    if (!mounted) return;
    final current = _providerRef?.version ?? 0;
    if (current != _lastSeenProviderVersion) {
      _lastSeenProviderVersion = current;
      onDataSync();
    }
  }

  @override
  void dispose() {
    if (_listeningToSingleton) {
      DataSyncProvider.instance.removeListener(_handleSingletonSync);
    }
    _providerRef?.removeListener(_handleProviderSync);
    super.dispose();
  }
}
