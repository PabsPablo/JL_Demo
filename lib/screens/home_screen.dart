import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../providers/auth_provider.dart';
import '../repositories/geoinfo_repo.dart';
import 'login_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GeoInfoRepository _geoInfoRepository = GeoInfoRepository();
  final TextEditingController _ipController = TextEditingController();

  bool _isLoading = false;
  bool _isHistoryLoading = false;
  String? _error;
  String? _ipValidationError;
  String? _historyError;
  String? _activeIp;
  bool _isHistoryExpanded = false;
  List<String> _historyIps = [];
  Map<String, dynamic>? _geoData;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadGeoInfo();
  }

  bool _isValidIpv4(String value) {
    final ipv4Regex = RegExp(
      r'^((25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)\.){3}(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)$',
    );
    return ipv4Regex.hasMatch(value);
  }

  Future<void> _onSearch() async {
    final ip = _ipController.text.trim();

    if (ip.isEmpty) {
      setState(() {
        _ipValidationError = null;
        _activeIp = null;
      });
      await _loadGeoInfo();
      return;
    }

    if (!_isValidIpv4(ip)) {
      setState(() {
        _ipValidationError = 'Enter a valid IPv4 address (e.g., 8.8.8.8).';
      });
      return;
    }

    setState(() {
      _ipValidationError = null;
      _activeIp = ip;
    });

    await _loadGeoInfo(ipAddress: ip, saveToHistory: true);
  }

  Future<void> _loadGeoInfo({
    String? ipAddress,
    bool saveToHistory = false,
  }) async {
    final queryIp = ipAddress?.trim();

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final geoInfo = await _geoInfoRepository.fetchGeoInfo(ipAddress: queryIp);

      if (!mounted) return;
      setState(() {
        _geoData = geoInfo;
        _activeIp = queryIp;
      });

      if (saveToHistory && queryIp != null && queryIp.isNotEmpty) {
        try {
          final token = ref.read(authProvider).token;
          await _geoInfoRepository.saveGeoInfoHistory(
            ipAddress: queryIp,
            geoInfo: geoInfo,
            token: token,
          );
          await _loadHistory(showErrorToast: false);
        } on GeoInfoException catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    } on GeoInfoException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHistory({bool showErrorToast = true}) async {
    if (!mounted) return;
    setState(() {
      _isHistoryLoading = true;
      _historyError = null;
    });

    try {
      final token = ref.read(authProvider).token;
      final items = await _geoInfoRepository.fetchGeoInfoHistory(token: token);

      if (!mounted) return;
      setState(() {
        _historyIps = items;
      });
    } on GeoInfoException catch (e) {
      if (!mounted) return;
      setState(() {
        _historyError = e.message;
      });

      if (showErrorToast) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (!mounted) return;
      setState(() {
        _isHistoryLoading = false;
      });
    }
  }

  Future<void> _selectHistoryIp(String ip) async {
    _ipController.text = ip;
    setState(() {
      _ipValidationError = null;
      _activeIp = ip;
    });

    await _loadGeoInfo(ipAddress: ip);
  }

  Future<void> _deleteHistoryIp(String ip) async {
    try {
      final token = ref.read(authProvider).token;
      await _geoInfoRepository.deleteGeoInfoHistory(
        ipAddress: ip,
        token: token,
      );

      if (!mounted) return;
      setState(() {
        _historyIps.remove(ip);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Removed $ip from history.')));
    } on GeoInfoException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _labelFromKey(String key) {
    final withSpaces = key.replaceAll('_', ' ');
    if (withSpaces.isEmpty) return key;
    return withSpaces[0].toUpperCase() + withSpaces.substring(1);
  }

  LatLng? _extractLatLng() {
    final locValue = _geoData?['loc']?.toString();
    if (locValue == null || locValue.trim().isEmpty) return null;

    final parts = locValue.split(',');
    if (parts.length != 2) return null;

    final latitude = double.tryParse(parts[0].trim());
    final longitude = double.tryParse(parts[1].trim());
    if (latitude == null || longitude == null) return null;

    return LatLng(latitude, longitude);
  }

  Widget _buildStateBody(ThemeData theme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error, size: 34),
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _loadGeoInfo(ipAddress: _activeIp),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_geoData == null || _geoData!.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.info_outline,
              size: 34,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              'No geo information available.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _loadGeoInfo(ipAddress: _activeIp),
              icon: const Icon(Icons.download),
              label: const Text('Load Info'),
            ),
          ],
        ),
      );
    }

    final entries = _geoData!.entries.toList();
    final location = _extractLatLng();
    final hasMap = location != null;

    return ListView.separated(
      itemCount: entries.length + (hasMap ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (hasMap && index == entries.length) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Location Map',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: location,
                        initialZoom: 9,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.jlabs_project',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: location,
                              width: 44,
                              height: 44,
                              child: Icon(
                                Icons.location_on,
                                color: theme.colorScheme.primary,
                                size: 34,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final entry = entries[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: Text(
                  _labelFromKey(entry.key),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.value?.toString() ?? '-',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _geoInfoRepository.dispose();
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();

              if (!context.mounted) return;

              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentHeight = (constraints.maxHeight - 40)
                .clamp(320.0, 900.0)
                .toDouble();

            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  height: contentHeight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.public,
                                    color: theme.colorScheme.onPrimaryContainer,
                                    size: 28,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'IP Geo Information',
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onPrimaryContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Live response from ipinfo.io/geo',
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onPrimaryContainer
                                                    .withOpacity(0.85),
                                              ),
                                        ),
                                        if (_activeIp != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            'Query: $_activeIp',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: theme
                                                      .colorScheme
                                                      .onPrimaryContainer
                                                      .withOpacity(0.9),
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () => _loadGeoInfo(
                                            ipAddress: _activeIp,
                                          ),
                                    tooltip: 'Refresh',
                                    icon: Icon(
                                      Icons.refresh,
                                      color:
                                          theme.colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _ipController,
                                    enabled: !_isLoading,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.search,
                                    onSubmitted: (_) {
                                      _onSearch();
                                    },
                                    decoration: InputDecoration(
                                      labelText: 'Search IP address',
                                      hintText:
                                          'e.g. 8.8.8.8 (leave empty for current IP)',
                                      prefixIcon: const Icon(Icons.search),
                                      border: const OutlineInputBorder(),
                                      errorText: _ipValidationError,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  height: 56,
                                  child: ElevatedButton.icon(
                                    onPressed: _isLoading ? null : _onSearch,
                                    icon: const Icon(Icons.travel_explore),
                                    label: const Text('Search'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ExpansionTile(
                                initiallyExpanded: _isHistoryExpanded,
                                onExpansionChanged: (expanded) {
                                  setState(() {
                                    _isHistoryExpanded = expanded;
                                  });
                                  if (expanded && _historyIps.isEmpty) {
                                    _loadHistory();
                                  }
                                },
                                leading: const Icon(Icons.history),
                                title: const Text('Search History'),
                                subtitle: Text(
                                  _isHistoryLoading
                                      ? 'Loading...'
                                      : '${_historyIps.length} item(s)',
                                ),
                                children: [
                                  if (_historyError != null)
                                    ListTile(
                                      dense: true,
                                      title: Text(
                                        _historyError!,
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        tooltip: 'Retry history',
                                        onPressed: _isHistoryLoading
                                            ? null
                                            : _loadHistory,
                                        icon: const Icon(Icons.refresh),
                                      ),
                                    )
                                  else if (_historyIps.isEmpty &&
                                      !_isHistoryLoading)
                                    const ListTile(
                                      dense: true,
                                      title: Text('No saved history yet.'),
                                    )
                                  else
                                    ..._historyIps.map(
                                      (ip) => ListTile(
                                        dense: true,
                                        title: Text(ip),
                                        onTap: _isLoading
                                            ? null
                                            : () => _selectHistoryIp(ip),
                                        trailing: IconButton(
                                          tooltip: 'Delete',
                                          onPressed: _isLoading
                                              ? null
                                              : () => _deleteHistoryIp(ip),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            Expanded(child: _buildStateBody(theme)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
