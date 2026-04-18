import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

void main() {
  runApp(const EPaperNfcApp());
}

class EPaperNfcApp extends StatelessWidget {
  const EPaperNfcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EPaper NFC Uploader',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: const ColorScheme.dark(
          brightness: Brightness.dark,
          primary: Colors.white,
          onPrimary: Colors.black,
          secondary: Colors.white,
          onSecondary: Colors.black,
          surface: Color(0xFF121212),
          onSurface: Colors.white,
          outline: Colors.white24,
        ),
        scaffoldBackgroundColor: Colors.black,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.black,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.white70,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1C1C1C),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white24),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white24),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white),
          ),
          labelStyle: const TextStyle(color: Colors.white70),
          hintStyle: const TextStyle(color: Colors.white30),
        ),
        cardColor: const Color(0xFF111111),
        textTheme: ThemeData.dark().textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
      ),
      home: const AppStartupPage(),
    );
  }
}

class AppStartupPage extends StatefulWidget {
  const AppStartupPage({super.key});

  @override
  State<AppStartupPage> createState() => _AppStartupPageState();
}

class _AppStartupPageState extends State<AppStartupPage> {
  @override
  void initState() {
    super.initState();
    _beginStartupSequence();
  }

  Future<void> _beginStartupSequence() async {
    await Future.delayed(const Duration(milliseconds: 2800));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 650),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const _AppTabsPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: SplashScreen());
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Center(
        child: Image.asset('assets/LOGO.png', width: 220, fit: BoxFit.contain),
      ),
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Center(
        child: Image.asset('assets/LOGO.png', width: 200, fit: BoxFit.contain),
      ),
    );
  }
}

class _AppTabsPage extends StatefulWidget {
  const _AppTabsPage();

  @override
  State<_AppTabsPage> createState() => _AppTabsPageState();
}

class _AppTabsPageState extends State<_AppTabsPage> {
  int _selectedIndex = 0;

  static const List<Widget> _pages = <Widget>[UploaderPage(), TraccarMapPage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.nfc_outlined),
            label: 'E-Paper',
          ),
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Map'),
        ],
      ),
    );
  }
}

class TraccarMapPage extends StatefulWidget {
  const TraccarMapPage({super.key});

  @override
  State<TraccarMapPage> createState() => _TraccarMapPageState();
}

class _TraccarMapPageState extends State<TraccarMapPage> {
  final TextEditingController _serverUrlController = TextEditingController(
    text: 'http://74.208.245.253:8082',
  );
  final TextEditingController _usernameController = TextEditingController(
    text: 'jansdale21@gmail.com',
  );
  final TextEditingController _passwordController = TextEditingController(
    text: 'Gateway_2105',
  );
  final TextEditingController _deviceIdController = TextEditingController(
    text: 'LATCH001',
  );
  final MapController _mapController = MapController();

  bool _loading = false;
  bool _showControls = false;
  String _status = 'Ready. Tap Load Latest Location.';
  LatLng? _latestPoint;
  DateTime? _latestFixTime;

  @override
  void dispose() {
    _serverUrlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _deviceIdController.dispose();
    super.dispose();
  }

  DateTime? _parseTraccarTime(dynamic value) {
    if (value is! String || value.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value)?.toUtc();
  }

  Map<String, dynamic>? _pickLatestPosition(List<dynamic> rows) {
    Map<String, dynamic>? winner;
    DateTime? winnerTime;

    for (final dynamic row in rows) {
      if (row is! Map<String, dynamic>) {
        continue;
      }
      final DateTime? candidateTime =
          _parseTraccarTime(row['fixTime']) ??
          _parseTraccarTime(row['deviceTime']) ??
          _parseTraccarTime(row['serverTime']);
      if (winner == null) {
        winner = row;
        winnerTime = candidateTime;
        continue;
      }
      if (candidateTime != null &&
          (winnerTime == null || candidateTime.isAfter(winnerTime))) {
        winner = row;
        winnerTime = candidateTime;
      }
    }

    return winner;
  }

  Future<int?> _resolveDeviceId(
    String normalizedBase,
    String deviceInput,
    Map<String, String> headers,
  ) async {
    final int? numericId = int.tryParse(deviceInput);
    if (numericId != null) {
      return numericId;
    }

    final Uri devicesUri = Uri.parse(
      '$normalizedBase/api/devices',
    ).replace(queryParameters: const <String, String>{'all': 'true'});
    final http.Response devicesResponse = await http
        .get(devicesUri, headers: headers)
        .timeout(const Duration(seconds: 20));

    if (devicesResponse.statusCode != 200) {
      throw StateError(
        'Failed to read devices list: HTTP ${devicesResponse.statusCode}',
      );
    }

    final dynamic decoded = jsonDecode(devicesResponse.body);
    if (decoded is! List<dynamic>) {
      throw StateError('Unexpected devices response format.');
    }

    final String q = deviceInput.trim().toLowerCase();
    for (final dynamic row in decoded) {
      if (row is! Map<String, dynamic>) {
        continue;
      }
      final String identifier = (row['uniqueId'] ?? '')
          .toString()
          .toLowerCase();
      final String name = (row['name'] ?? '').toString().toLowerCase();
      if (identifier == q || name == q) {
        final dynamic id = row['id'];
        if (id is int) {
          return id;
        }
      }
    }

    return null;
  }

  Future<void> _loadLatestLocation() async {
    final String baseUrl = _serverUrlController.text.trim();
    final String username = _usernameController.text.trim();
    final String password = _passwordController.text;
    final String deviceInput = _deviceIdController.text.trim();

    if (baseUrl.isEmpty ||
        username.isEmpty ||
        password.isEmpty ||
        deviceInput.isEmpty) {
      setState(() {
        _status =
            'Complete server URL, username, password, and device ID or identifier.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _status = 'Fetching latest location from Traccar...';
    });

    try {
      final String normalizedBase = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final String basicToken = base64Encode(
        utf8.encode('$username:$password'),
      );
      final Map<String, String> headers = <String, String>{
        'Authorization': 'Basic $basicToken',
        'Accept': 'application/json',
      };
      final int? deviceId = await _resolveDeviceId(
        normalizedBase,
        deviceInput,
        headers,
      );
      if (deviceId == null) {
        throw StateError(
          'Device "$deviceInput" not found. Use ID, name, or identifier.',
        );
      }

      final Uri uri = Uri.parse('$normalizedBase/api/positions').replace(
        queryParameters: <String, String>{'deviceId': deviceId.toString()},
      );

      final http.Response response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw StateError('Traccar API error: HTTP ${response.statusCode}');
      }

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! List<dynamic>) {
        throw StateError('Unexpected Traccar response format.');
      }
      if (decoded.isEmpty) {
        setState(() {
          _status = 'No positions returned for device ID $deviceId.';
        });
        return;
      }

      final Map<String, dynamic>? latest = _pickLatestPosition(decoded);
      if (latest == null) {
        setState(() {
          _status = 'No valid position object found in response.';
        });
        return;
      }

      final num? latNum = latest['latitude'] as num?;
      final num? lonNum = latest['longitude'] as num?;
      if (latNum == null || lonNum == null) {
        throw StateError('Position is missing latitude/longitude.');
      }

      final LatLng point = LatLng(latNum.toDouble(), lonNum.toDouble());
      final DateTime? fixTime =
          _parseTraccarTime(latest['fixTime']) ??
          _parseTraccarTime(latest['deviceTime']) ??
          _parseTraccarTime(latest['serverTime']);

      if (!mounted) {
        return;
      }
      setState(() {
        _latestPoint = point;
        _latestFixTime = fixTime;
        _status = 'Location loaded for device $deviceId.';
      });
      _mapController.move(point, 16);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _status = 'Failed to load location: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final LatLng center = _latestPoint ?? const LatLng(14.5995, 120.9842);

    return Scaffold(
      appBar: AppBar(title: const Text('LATCH')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Traccar Map',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(initialCenter: center, initialZoom: 13),
                  children: <Widget>[
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.latch',
                    ),
                    if (_latestPoint != null)
                      MarkerLayer(
                        markers: <Marker>[
                          Marker(
                            point: _latestPoint!,
                            width: 48,
                            height: 48,
                            child: const Icon(
                              Icons.location_pin,
                              color: Colors.red,
                              size: 42,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ExpansionTile(
                initiallyExpanded: false,
                onExpansionChanged: (bool expanded) {
                  setState(() {
                    _showControls = expanded;
                  });
                },
                title: const Text('Connection Settings'),
                subtitle: Text(
                  _showControls
                      ? 'Tap to hide fields'
                      : 'Tap to edit server/login/device',
                ),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Column(
                      children: <Widget>[
                        TextField(
                          controller: _serverUrlController,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Traccar Server URL',
                            hintText: 'http://your-traccar-host:8082',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _usernameController,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _deviceIdController,
                          decoration: const InputDecoration(
                            labelText: 'Device ID or Identifier',
                            hintText: 'Example: 12 or LATCH001',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _loadLatestLocation,
                icon: const Icon(Icons.my_location_outlined),
                label: Text(_loading ? 'Loading...' : 'Load Latest Location'),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _status,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (_latestFixTime != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Fix time (UTC): ${_latestFixTime!.toIso8601String()}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum NfcWriteMode { ndef, isoDepRaw }

enum _LogLevel { info, success, warning, error }

enum _RotationMode { deg0, deg90, deg180, deg270 }

enum _ApkScanMode { horizontal, vertical }

enum _AccentColor { red, yellow }

enum _ApkColorPipeline { fourColorPacked, dualPlane }

enum _PreviewMode { source, panel }

class _LogEntry {
  const _LogEntry({required this.line, required this.level});

  final String line;
  final _LogLevel level;
}

class UploaderPage extends StatefulWidget {
  const UploaderPage({super.key});

  @override
  State<UploaderPage> createState() => _UploaderPageState();
}

class _UploaderPageState extends State<UploaderPage> {
  static const int targetWidth = 240;
  static const int targetHeight = 416;
  static const int tagCapacityBytes = 498;
  static const int fitWidth = 48;
  static const int fitHeight = 82;
  static const int maxLogLines = 300;

  final ImagePicker _picker = ImagePicker();

  final TextEditingController _initCommandsController = TextEditingController(
    text: '',
  );
  final TextEditingController _chunkPrefixController = TextEditingController(
    text: '00D60000',
  );
  final TextEditingController _finalCommandsController = TextEditingController(
    text: '',
  );
  final TextEditingController _chunkSizeController = TextEditingController(
    text: '220',
  );
  final TextEditingController _probeCommandsController = TextEditingController(
    text:
        '00A4040007D2760000850101\n00A4000C02E103\n00B000000F\n00A4000C02E104\n00B0000002',
  );
  final TextEditingController
  _refreshSequencesController = TextEditingController(
    text:
        '00A4040007D2760000850101\n00A4000C02E103\n00B000000F\n\n00A4040007D2760000850101\n00A4000C02E104\n00B0000002\n\n00A4040007D2760000850101\n00A4000C02E104\n00B000000F',
  );
  final TextEditingController _refreshRepeatController = TextEditingController(
    text: '2',
  );
  final TextEditingController _refreshDelayMsController = TextEditingController(
    text: '250',
  );
  final TextEditingController _apduPacingMsController = TextEditingController(
    text: '0',
  );
  final TextEditingController _postWriteSettleMsController =
      TextEditingController(text: '0');
  final TextEditingController _f0PlaneController = TextEditingController(
    text: '00',
  );
  final TextEditingController _f0FixedBlockCountController =
      TextEditingController(text: '0');
  final TextEditingController _f0StartBlockController = TextEditingController(
    text: '0',
  );
  final TextEditingController _isoDepTimeoutMsController =
      TextEditingController(text: '50000');
  final TextEditingController _codeWhiteController = TextEditingController(
    text: '0',
  );
  final TextEditingController _codeBlackController = TextEditingController(
    text: '3',
  );
  final TextEditingController _codeRedController = TextEditingController(
    text: '2',
  );
  final TextEditingController _codeYellowController = TextEditingController(
    text: '1',
  );

  Uint8List? _originalBytes;
  Uint8List? _previewPngBytes;
  Uint8List? _packedFrameBytes;
  Uint8List? _packedFramePlane1Bytes;

  final bool _invert = false;
  bool _dither = true;
  bool _fitToTagCapacity = true;
  bool _type4NlenFraming = false;
  final double _threshold = 128;
  bool _busy = false;
  String _status = 'Pick an image to begin.';
  NfcWriteMode _mode = NfcWriteMode.isoDepRaw;
  bool _autoOffsetP1P2 = false;
  bool _appendLe = true;
  bool _useF0D2BlockWrite = false;
  bool _useF0FixedBlockCount = false;
  bool _autoResumeF0FromLastBlock = true;
  bool _autoRunApkRefreshFlow = true;
  bool _useApkColorMapping = true;
  bool _uploadSecondColorPlane = false;
  _ApkScanMode _apkScanMode = _ApkScanMode.horizontal;
  _AccentColor _accentColor = _AccentColor.red;
  _ApkColorPipeline _apkColorPipeline = _ApkColorPipeline.fourColorPacked;
  bool _apkPixelizedResize = true;
  bool _photoPreserveQuantization = true;
  final bool _lockToApkExact = true;
  bool _txNibbleSwap = false;
  bool _txBitReverse = false;
  bool _packColumnMajor = false;
  bool _packLsbFirst = false;
  bool _mirrorX = false;
  bool _mirrorY = false;
  _RotationMode _rotationMode = _RotationMode.deg0;
  final _PreviewMode _previewMode = _PreviewMode.panel;
  String _vendorFramePreview = '';
  final List<_LogEntry> _nfcLogs = <_LogEntry>[];
  int _frameWidth = targetWidth;
  int _frameHeight = targetHeight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _applyApkExactFlowPreset();
    });
  }

  @override
  void dispose() {
    _initCommandsController.dispose();
    _chunkPrefixController.dispose();
    _finalCommandsController.dispose();
    _chunkSizeController.dispose();
    _probeCommandsController.dispose();
    _refreshSequencesController.dispose();
    _refreshRepeatController.dispose();
    _refreshDelayMsController.dispose();
    _apduPacingMsController.dispose();
    _postWriteSettleMsController.dispose();
    _f0PlaneController.dispose();
    _f0FixedBlockCountController.dispose();
    _f0StartBlockController.dispose();
    _isoDepTimeoutMsController.dispose();
    _codeWhiteController.dispose();
    _codeBlackController.dispose();
    _codeRedController.dispose();
    _codeYellowController.dispose();
    super.dispose();
  }

  int _parseMs(TextEditingController controller, int fallback) {
    final int v = int.tryParse(controller.text.trim()) ?? fallback;
    return v < 0 ? 0 : v;
  }

  bool _isStrictApkCloneActive() {
    return _lockToApkExact &&
        _useApkColorMapping &&
        !_fitToTagCapacity &&
        _apkColorPipeline == _ApkColorPipeline.fourColorPacked;
  }

  Future<void> _configureIsoDepSession(IsoDepAndroid isoDep) async {
    final int timeoutMs = _parseMs(_isoDepTimeoutMsController, 50000);
    if (timeoutMs <= 0) {
      return;
    }
    try {
      final dynamic dynIsoDep = isoDep;
      await dynIsoDep.setTimeout(timeoutMs);
      _appendLog('IsoDep timeout set to ${timeoutMs}ms (APK-style).');
    } catch (_) {
      _appendLog(
        'IsoDep timeout API not available in this plugin build; using default timeout.',
        level: _LogLevel.warning,
      );
    }
  }

  Future<void> _runProbe() async {
    final NfcAvailability availability = await NfcManager.instance
        .checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() {
        _status = 'NFC is not available on this device.';
      });
      _appendLog('NFC unavailable: $availability', level: _LogLevel.error);
      return;
    }

    final List<Uint8List> probeCommands = _parseHexCommands(
      _probeCommandsController.text,
    );
    if (probeCommands.isEmpty) {
      setState(() {
        _status = 'No probe commands configured.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Hold your tag near the phone for APDU probe...';
    });

    _appendLog('=== APDU probe ===');

    await NfcManager.instance.startSession(
      pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
      onDiscovered: (NfcTag tag) async {
        try {
          final IsoDepAndroid? isoDep = IsoDepAndroid.from(tag);
          if (isoDep == null) {
            throw StateError('Tag does not expose IsoDep on Android.');
          }
          await _configureIsoDepSession(isoDep);

          final int maxTx = await isoDep.getMaxTransceiveLength();
          _appendLog('Probe IsoDep connected. maxTx=$maxTx');

          for (int i = 0; i < probeCommands.length; i++) {
            await _sendApdu(
              isoDep,
              probeCommands[i],
              label: 'probe ${i + 1}/${probeCommands.length}',
              failOnStatus: false,
            );
          }

          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Probe complete. Check NFC Log.';
          });
        } catch (e) {
          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Probe failed: $e';
          });
          _appendLog('Probe failed: $e', level: _LogLevel.error);
        }
      },
    );
  }

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) {
      return;
    }

    final Uint8List bytes = await file.readAsBytes();
    if (!mounted) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Preview image'),
          content: SizedBox(
            width: 320,
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Use this image'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _originalBytes = bytes;
      _status = 'Image selected. Processing...';
    });

    await _rebuildImagePipeline();
  }

  Future<void> _openPhotoEditor() async {
    final Uint8List? src = _originalBytes;
    if (src == null || _busy) {
      return;
    }

    final Uint8List? edited = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (BuildContext context) => EpaperPhotoEditorPage(
          sourceBytes: src,
          targetWidth: targetWidth,
          targetHeight: targetHeight,
        ),
      ),
    );

    if (edited == null || !mounted) {
      return;
    }

    final Uint8List? normalized = await _normalizeToEpaperResolution(edited);
    if (normalized == null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _status = 'Edited image failed to decode. Try a different image.';
      });
      return;
    }

    setState(() {
      _originalBytes = normalized;
      _status =
          'Edited image applied (${targetWidth}x$targetHeight). Processing...';
    });
    await _rebuildImagePipeline();
  }

  Future<Uint8List?> _normalizeToEpaperResolution(Uint8List bytes) async {
    final img.Image? decoded = await _decodeSourceImage(bytes);
    if (decoded == null) {
      return null;
    }
    final img.Image normalized = _resizeToCover(decoded, targetWidth, targetHeight);
    return Uint8List.fromList(img.encodePng(normalized));
  }

  Future<img.Image?> _decodeSourceImage(Uint8List src) async {
    final img.Image? decoded = img.decodeImage(src);
    if (decoded != null) {
      return decoded;
    }

    try {
      final ui.Codec codec = await ui.instantiateImageCodec(src);
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ui.Image image = frame.image;
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) {
        return null;
      }

      return img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: byteData.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _rebuildImagePipeline() async {
    final Uint8List? src = _originalBytes;
    if (src == null) {
      return;
    }

    final img.Image? decoded = await _decodeSourceImage(src);
    if (decoded == null) {
      setState(() {
        _status = 'Failed to decode image. Please choose a different file.';
      });
      return;
    }

    final int processW = _fitToTagCapacity ? fitWidth : targetWidth;
    final int processH = _fitToTagCapacity ? fitHeight : targetHeight;
    final bool swapWh =
        _rotationMode == _RotationMode.deg90 ||
        _rotationMode == _RotationMode.deg270;

    final bool strictApkClone = _isStrictApkCloneActive();

    img.Image working = _resizeToCover(
      decoded,
      swapWh ? processH : processW,
      swapWh ? processW : processH,
      interpolation:
          (_useApkColorMapping &&
              !_fitToTagCapacity &&
              (strictApkClone || _apkPixelizedResize))
          ? img.Interpolation.nearest
          : img.Interpolation.cubic,
    );

    switch (_rotationMode) {
      case _RotationMode.deg0:
        break;
      case _RotationMode.deg90:
        working = img.copyRotate(working, angle: 90);
      case _RotationMode.deg180:
        working = img.copyRotate(working, angle: 180);
      case _RotationMode.deg270:
        working = img.copyRotate(working, angle: 270);
    }

    if (_mirrorX) {
      working = img.flipHorizontal(working);
    }
    if (_mirrorY) {
      working = img.flipVertical(working);
    }

    final _PreparedFrame prepared = _useApkColorMapping && !_fitToTagCapacity
        ? _prepareApkColorFrame(
            working,
            threshold: strictApkClone ? 128 : _threshold,
            dither: strictApkClone ? true : _dither,
            scanMode: strictApkClone ? _ApkScanMode.horizontal : _apkScanMode,
            accentColor: _accentColor,
            pipeline: _apkColorPipeline,
            photoPreserve: strictApkClone ? false : _photoPreserveQuantization,
            codeWhite: strictApkClone
                ? 1
                : (int.tryParse(_codeWhiteController.text.trim()) ?? 0).clamp(
                    0,
                    3,
                  ),
            codeBlack: strictApkClone
                ? 0
                : (int.tryParse(_codeBlackController.text.trim()) ?? 3).clamp(
                    0,
                    3,
                  ),
            codeRed: strictApkClone
                ? 3
                : (int.tryParse(_codeRedController.text.trim()) ?? 2).clamp(
                    0,
                    3,
                  ),
            codeYellow: strictApkClone
                ? 2
                : (int.tryParse(_codeYellowController.text.trim()) ?? 1).clamp(
                    0,
                    3,
                  ),
          )
        : _prepareMonochromeFrame(
            working,
            threshold: _threshold,
            invert: _invert,
            dither: _dither,
            columnMajor: _packColumnMajor,
            lsbFirst: _packLsbFirst,
          );

    final Uint8List sourcePreviewPng = Uint8List.fromList(
      img.encodePng(working),
    );
    final bool isApkColorPath = _useApkColorMapping && !_fitToTagCapacity;
    final Uint8List selectedPreviewPng = isApkColorPath
        ? (_previewMode == _PreviewMode.source
              ? sourcePreviewPng
              : prepared.previewPng)
        : prepared.previewPng;

    setState(() {
      _previewPngBytes = selectedPreviewPng;
      _packedFrameBytes = prepared.packed;
      _packedFramePlane1Bytes = prepared.packedPlane1;
      _frameWidth = processW;
      _frameHeight = processH;
      _status = prepared.packedPlane1 == null
          ? 'Ready: ${prepared.packed.length} bytes (${processW}x$processH, 1-bit).'
          : 'Ready: plane0=${prepared.packed.length}B plane1=${prepared.packedPlane1!.length}B (${processW}x$processH, APK ${_apkColorPipeline == _ApkColorPipeline.fourColorPacked ? '4-color packed' : 'dual-plane'}).';
    });
  }

  void _applyZ1QuickPreset() {
    _applyApkExactFlowPreset();
    _appendLog(
      'Loaded Z1 quick preset alias -> APK exact flow.',
      level: _LogLevel.info,
    );
  }

  int _vendorCrc(List<int> bytes) {
    int sum = 0;
    for (final int b in bytes) {
      sum = (sum + b) & 0xFF;
    }
    return (0xFF - sum) & 0xFF;
  }

  Uint8List _vendorExecFrame(int cmd) {
    final List<int> body = <int>[0x7F, 0xF7, cmd & 0xFF];
    body.add(_vendorCrc(body));
    return Uint8List.fromList(body);
  }

  String _hexCompact(Uint8List bytes) {
    return bytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
  }

  String _buildUpdateBinaryCommand(int offset, Uint8List data) {
    final List<int> cmd = <int>[
      0x00,
      0xD6,
      (offset >> 8) & 0xFF,
      offset & 0xFF,
      data.length,
      ...data,
    ];
    return _hexCompact(Uint8List.fromList(cmd));
  }

  String _buildNoDataApdu(int ins, int p1, int p2) {
    final List<int> cmd = <int>[0x00, ins & 0xFF, p1 & 0xFF, p2 & 0xFF, 0x00];
    return _hexCompact(Uint8List.fromList(cmd));
  }

  void _applyVendorBridgeProbePreset() {
    final Uint8List param = _vendorExecFrame(0x01);
    final Uint8List status = _vendorExecFrame(0x02);
    final Uint8List send = _vendorExecFrame(0x05);
    final Uint8List refreshFront = _vendorExecFrame(0x03);
    final Uint8List refreshBack = _vendorExecFrame(0x04);

    final List<String> direct = <String>[
      _hexCompact(param),
      _hexCompact(status),
      _hexCompact(send),
      _hexCompact(refreshFront),
      _hexCompact(refreshBack),
    ];

    final List<String> wrapped = <String>[
      _buildUpdateBinaryCommand(0x0000, param),
      _buildUpdateBinaryCommand(0x0004, status),
      _buildUpdateBinaryCommand(0x0008, send),
      _buildUpdateBinaryCommand(0x000C, refreshFront),
      _buildUpdateBinaryCommand(0x0010, refreshBack),
      '00D1000000',
      '00B0000014',
    ];

    setState(() {
      _chunkPrefixController.text = '00D60000';
      _autoOffsetP1P2 = true;
      _appendLe = false;
      _probeCommandsController.text = <String>[
        ...direct,
        '00A4040007D2760000850101',
        '00A4000C02E103',
        '00B000000F',
        '00A4000C02E104',
        '00B0000002',
        '00D1000000',
        ...wrapped,
      ].join('\n');

      _refreshSequencesController.text = <String>[
        direct.join('\n'),
        wrapped.join('\n'),
      ].join('\n\n');

      _finalCommandsController.text = <String>[
        _hexCompact(refreshFront),
        _hexCompact(refreshBack),
        '00D1000000',
        _buildUpdateBinaryCommand(0x000C, refreshFront),
        _buildUpdateBinaryCommand(0x0010, refreshBack),
      ].join('\n');

      _apduPacingMsController.text = '120';
      _postWriteSettleMsController.text = '1200';

      _status =
          'Vendor bridge probe preset loaded. Run APDU Probe, then Refresh Tester.';
    });
    _appendLog('Loaded vendor bridge probe preset.');
  }

  void _applyInsSweepProbePreset() {
    final List<String> commands = <String>[
      '00A4040007D2760000850101',
      '00A4000C02E103',
      '00B000000F',
      '00A4000C02E104',
      '00B0000002',
    ];

    for (int ins = 0xC0; ins <= 0xCF; ins++) {
      commands.add(
        '00${ins.toRadixString(16).padLeft(2, '0').toUpperCase()}000000',
      );
    }
    for (int ins = 0xD0; ins <= 0xDF; ins++) {
      commands.add(
        '00${ins.toRadixString(16).padLeft(2, '0').toUpperCase()}000000',
      );
    }

    setState(() {
      _chunkPrefixController.text = '00D60000';
      _autoOffsetP1P2 = true;
      _appendLe = false;
      _probeCommandsController.text = commands.join('\n');
      _refreshSequencesController.text =
          '00D1000000\n\n00D2000000\n\n00D3000000\n\n00D4000000';
      _apduPacingMsController.text = '80';
      _postWriteSettleMsController.text = '800';
      _status =
          'INS sweep preset loaded (00C0..00CF + 00D0..00DF). Run APDU Probe and share non-6E00 hits.';
    });
    _appendLog('Loaded INS sweep probe preset.');
  }

  void _applyD1D5D6FocusedPreset() {
    setState(() {
      _chunkPrefixController.text = '00D60000';
      _autoOffsetP1P2 = true;
      _appendLe = false;
      _probeCommandsController.text = <String>[
        '00A4040007D2760000850101',
        '00A4000C02E104',
        '00B0000002',
        '00D1000000',
        '00D5000000',
        '00D6000000',
        '00D1000000',
        '00B0000002',
      ].join('\n');

      _refreshSequencesController.text = <String>[
        // Baseline read/status cycle.
        '00D1000000\n00D5000000\n00D6000000\n00D1000000',
        // Same cycle but with file reselection around it.
        '00A4040007D2760000850101\n00A4000C02E104\n00D5000000\n00D6000000\n00D1000000',
      ].join('\n\n');

      _finalCommandsController.text = <String>[
        '00D5000000',
        '00D6000000',
        '00D1000000',
      ].join('\n');

      _apduPacingMsController.text = '300';
      _postWriteSettleMsController.text = '2000';

      _status =
          'Focused D1/D5/D6 preset loaded. Write NFC first, then run Refresh Tester.';
    });
    _appendLog('Loaded focused D1/D5/D6 preset.');
  }

  void _applyD5D6ModeSweepPreset() {
    final List<int> p1Values = <int>[0x00, 0x01, 0x02, 0x10, 0x20, 0x40, 0x80];
    final List<int> p2Values = <int>[0x00, 0x01];

    final List<String> probe = <String>[
      '00A4040007D2760000850101',
      '00A4000C02E104',
      '00B0000002',
      '00D1000000',
      '00D5000000',
      '00D6000000',
    ];

    for (final int p1 in p1Values) {
      for (final int p2 in p2Values) {
        probe.add(_buildNoDataApdu(0xD5, p1, p2));
        probe.add(_buildNoDataApdu(0xD6, p1, p2));
        probe.add('00D1000000');
      }
    }

    final List<String> groups = <String>[];
    for (final int p1 in p1Values) {
      groups.add(
        <String>[
          _buildNoDataApdu(0xD5, p1, 0x00),
          _buildNoDataApdu(0xD6, p1, 0x00),
          '00D1000000',
        ].join('\n'),
      );
    }

    setState(() {
      _chunkPrefixController.text = '00D60000';
      _autoOffsetP1P2 = true;
      _appendLe = false;
      _probeCommandsController.text = probe.join('\n');
      _refreshSequencesController.text = groups.join('\n\n');
      _finalCommandsController.text = '00D5000000\n00D6000000\n00D1000000';
      _refreshRepeatController.text = '1';
      _refreshDelayMsController.text = '600';
      _apduPacingMsController.text = '450';
      _postWriteSettleMsController.text = '3000';
      _status =
          'D5/D6 mode sweep loaded. Keep tag steady and run Probe, then Refresh Tester.';
    });
    _appendLog('Loaded D5/D6 mode sweep preset.');
  }

  void _applyApkExactFlowPreset() {
    setState(() {
      _mode = NfcWriteMode.isoDepRaw;
      _dither = true;
      _fitToTagCapacity = false;
      _type4NlenFraming = false;
      _useF0D2BlockWrite = true;
      _useF0FixedBlockCount = true;
      _autoResumeF0FromLastBlock = true;
      _autoRunApkRefreshFlow = true;
      _useApkColorMapping = true;
      _uploadSecondColorPlane = false;
      _apkScanMode = _ApkScanMode.horizontal;
      _accentColor = _AccentColor.red;
      _apkColorPipeline = _ApkColorPipeline.fourColorPacked;
      _apkPixelizedResize = true;
      _photoPreserveQuantization = false;
      _txNibbleSwap = false;
      _txBitReverse = false;
      _packColumnMajor = false;
      _packLsbFirst = false;
      _mirrorX = false;
      _mirrorY = false;
      _rotationMode = _RotationMode.deg0;
      _f0PlaneController.text = '00';
      _f0FixedBlockCountController.text = '100';
      _f0StartBlockController.text = '0';
      _codeWhiteController.text = '1';
      _codeBlackController.text = '0';
      _codeRedController.text = '3';
      _codeYellowController.text = '2';
      _chunkPrefixController.text = 'F0D20000';
      _chunkSizeController.text = '250';
      _autoOffsetP1P2 = false;
      _appendLe = false;

      _initCommandsController.text =
          '00A4040007D2760000850101\n00D1000000\nF0D8000005000000000E';
      _finalCommandsController.text = '';
      _refreshSequencesController.text = <String>[
        'F0D4050000\nF0DE000001\nF0DE000001\nF0DE000001',
        'F0D4850000\nF0DE000001\nF0DE000001\nF0DE000001',
      ].join('\n\n');
      _probeCommandsController.text = <String>[
        '00A4040007D2760000850101',
        '00D1000000',
        'F0D8000005000000000E',
        'F0D4050000',
        'F0DE000001',
      ].join('\n');
      _refreshRepeatController.text = '1';
      _refreshDelayMsController.text = '0';
      _apduPacingMsController.text = '0';
      _postWriteSettleMsController.text = '0';
      _isoDepTimeoutMsController.text = '50000';
    });

    // Rebuild image with new preset flags
    if (_originalBytes != null) {
      _rebuildImagePipeline();
    }
  }

  String _responseHex(Uint8List response) {
    return response
        .map((int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
  }

  bool _isLikelyTagLostError(Object error) {
    final String text = error.toString();
    return text.contains('TagLostException') ||
        text.contains('Tag was lost') ||
        text.contains('tag_not_found') ||
        text.contains('Tag is out of date') ||
        text.contains('out of date') ||
        text.contains('Permission Denial') ||
        text.contains('SecurityException') ||
        text.contains('I/O error') ||
        text.contains('socket') ||
        text.contains('Connection') ||
        text.contains('disconnected') ||
        text.contains('timeout');
  }

  bool _isSensitiveApduLabel(String label) {
    final String lower = label.toLowerCase();
    return lower.contains('f0d2') ||
        lower.contains('block') ||
        lower.contains('trigger') ||
        lower.contains('refresh') ||
        lower.contains('final') ||
        lower.contains('commit') ||
        lower.contains('poll');
  }

  int _tagLostRetryDelayMs(String label, int retry) {
    final bool sensitive = _isSensitiveApduLabel(label);
    final int base = sensitive ? 800 : 400;
    final int step = sensitive ? 250 : 100;
    return base + (retry * step);
  }

  int _statusRetryDelayMs(String label, int retry) {
    final bool sensitive = _isSensitiveApduLabel(label);
    final int base = sensitive ? 1200 : 500;
    final int step = sensitive ? 500 : 250;
    return base + (retry * step);
  }

  int? _extractF0TagLostBlock(Object error) {
    final RegExp re = RegExp(r'F0D2_TAG_LOST_AT_BLOCK:(\d+)');
    final Match? match = re.firstMatch(error.toString());
    if (match == null) {
      return null;
    }
    return int.tryParse(match.group(1) ?? '');
  }

  bool _isRefreshTagLostError(Object error) {
    return error.toString().contains('F0D2_REFRESH_TAG_LOST');
  }

  Future<bool> _apkExactRefreshPoll(
    IsoDepAndroid isoDep, {
    required int refreshIndex,
    required bool firstBranchUsed,
    required bool variantMode85Used,
  }) async {
    const int maxPolls = 1000;
    for (int i = 0; i < maxPolls; i++) {
      Uint8List poll;
      try {
        poll = await _sendApdu(
          isoDep,
          Uint8List.fromList(<int>[0xF0, 0xDE, 0x00, 0x00, 0x01]),
          label: 'apk exact poll ${i + 1}',
          failOnStatus: false,
        );
      } catch (e) {
        if (_isLikelyTagLostError(e)) {
          _appendLog(
            'F0DE: tag lost during poll (treating as success).',
            level: _LogLevel.warning,
          );
          return true;
        }
        rethrow;
      }
      final String pollHex = _responseHex(poll);
      if (pollHex == '009000' || pollHex == '019000') {
        _appendLog(
          'F0DE poll success: $pollHex after $i attempts',
          level: _LogLevel.success,
        );
        return true;
      }
      if (pollHex == '698A') {
        _appendLog('F0DE failed: 698A', level: _LogLevel.error);
        return false;
      }
      if (pollHex == '6986') {
        _appendLog('F0DE failed: 6986', level: _LogLevel.error);
        return false;
      }
      if (pollHex == '68C6') {
        if (!firstBranchUsed) {
          _appendLog(
            'F0DE got 68C6: retrying F0D4 with first branch.',
            level: _LogLevel.warning,
          );
          return _apkExactRefreshTrigger(
            isoDep,
            refreshIndex: refreshIndex,
            firstBranchUsed: true,
            variantMode85Used: false,
          );
        }
        if (!variantMode85Used) {
          _appendLog(
            'F0DE got 68C6: retrying F0D4 with mode 85.',
            level: _LogLevel.warning,
          );
          return _apkExactRefreshTrigger(
            isoDep,
            refreshIndex: refreshIndex,
            firstBranchUsed: true,
            variantMode85Used: true,
          );
        }
        _appendLog('F0DE failed: repeated 68C6.', level: _LogLevel.error);
        return false;
      }
    }
    _appendLog('F0DE exhausted max polls ($maxPolls).', level: _LogLevel.error);
    return false;
  }

  Future<bool> _apkExactRefreshTrigger(
    IsoDepAndroid isoDep, {
    required int refreshIndex,
    required bool firstBranchUsed,
    required bool variantMode85Used,
  }) async {
    int retries6986 = 5;

    while (true) {
      final int mode = variantMode85Used ? 0x85 : 0x05;
      final Uint8List triggerCmd = Uint8List.fromList(<int>[
        0xF0,
        0xD4,
        mode,
        refreshIndex & 0xFF,
        0x00,
      ]);

      Uint8List triggerResp;
      try {
        triggerResp = await _sendApdu(
          isoDep,
          triggerCmd,
          label:
              'apk exact trigger mode=0x${mode.toRadixString(16).toUpperCase()}',
          failOnStatus: false,
        );
      } catch (e) {
        if (_isLikelyTagLostError(e)) {
          _appendLog(
            'F0D4 trigger: tag lost (likely refresh started).',
            level: _LogLevel.warning,
          );
          return true;
        }
        rethrow;
      }

      final String triggerHex = _responseHex(triggerResp);
      if (triggerHex == '019000') {
        _appendLog('F0D4 immediate success: 019000', level: _LogLevel.success);
        return true;
      }
      if (triggerHex == '009000' || triggerHex == '9000') {
        _appendLog(
          'F0D4 accepted (009000/9000), starting poll...',
          level: _LogLevel.info,
        );
        return _apkExactRefreshPoll(
          isoDep,
          refreshIndex: refreshIndex,
          firstBranchUsed: firstBranchUsed,
          variantMode85Used: variantMode85Used,
        );
      }
      if (triggerHex == '698A') {
        _appendLog('F0D4 failed: 698A', level: _LogLevel.error);
        return false;
      }
      if (triggerHex == '6986') {
        if (retries6986 > 0) {
          retries6986--;
          _appendLog(
            'F0D4 got 6986, retrying ($retries6986 left).',
            level: _LogLevel.warning,
          );
          continue;
        }
        _appendLog(
          'F0D4 failed: repeated 6986 (out of retries).',
          level: _LogLevel.error,
        );
        return false;
      }
      if (triggerHex == '68C6') {
        if (!firstBranchUsed) {
          _appendLog(
            'F0D4 got 68C6: retry with first branch.',
            level: _LogLevel.warning,
          );
          return _apkExactRefreshTrigger(
            isoDep,
            refreshIndex: refreshIndex,
            firstBranchUsed: true,
            variantMode85Used: false,
          );
        }
        if (!variantMode85Used) {
          _appendLog(
            'F0D4 got 68C6: retry with mode 85.',
            level: _LogLevel.warning,
          );
          return _apkExactRefreshTrigger(
            isoDep,
            refreshIndex: refreshIndex,
            firstBranchUsed: true,
            variantMode85Used: true,
          );
        }
        _appendLog('F0D4 failed: repeated 68C6.', level: _LogLevel.error);
        return false;
      }

      final Uint8List fallbackCmd = Uint8List.fromList(<int>[
        0xF0,
        0xD4,
        mode,
        refreshIndex & 0xFF,
        0x00,
      ]);
      final Uint8List fallbackResp = await _sendApdu(
        isoDep,
        fallbackCmd,
        label: 'apk exact fallback',
        failOnStatus: false,
      );
      final String fallbackHex = _responseHex(fallbackResp);
      if (fallbackHex == '9000' ||
          fallbackHex == '009000' ||
          fallbackHex == '019000') {
        _appendLog(
          'F0D4 fallback success: $fallbackHex',
          level: _LogLevel.success,
        );
        return true;
      }
      _appendLog(
        'F0D4 unknown response: $triggerHex (fallback=$fallbackHex). Treating as error.',
        level: _LogLevel.error,
      );
      return false;
    }
  }

  Future<bool> _runApkRefreshWithRetries(
    IsoDepAndroid isoDep, {
    required int attempts,
    required int gapMs,
  }) async {
    final int safeAttempts = attempts < 1 ? 1 : attempts;
    for (int attempt = 1; attempt <= safeAttempts; attempt++) {
      _appendLog(
        'APK refresh attempt $attempt/$safeAttempts',
        level: _LogLevel.info,
      );

      final bool ok = await _apkExactRefreshTrigger(
        isoDep,
        refreshIndex: 0,
        firstBranchUsed: false,
        variantMode85Used: false,
      );

      if (ok) {
        return true;
      }

      if (attempt < safeAttempts && gapMs > 0) {
        _appendLog('Waiting ${gapMs}ms before retry...', level: _LogLevel.info);
        await Future<void>.delayed(Duration(milliseconds: gapMs));
      }
    }
    return false;
  }

  Future<void> _runApkRefreshFlow() async {
    final NfcAvailability availability = await NfcManager.instance
        .checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() {
        _status = 'NFC is not available on this device.';
      });
      _appendLog('NFC unavailable: $availability', level: _LogLevel.error);
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Hold your tag near phone for APK refresh flow...';
    });
    _appendLog('=== APK refresh flow ===');

    await NfcManager.instance.startSession(
      pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
      onDiscovered: (NfcTag tag) async {
        try {
          final IsoDepAndroid? isoDep = IsoDepAndroid.from(tag);
          if (isoDep == null) {
            throw StateError('Tag does not expose IsoDep on Android.');
          }
          await _configureIsoDepSession(isoDep);

          await _sendApdu(
            isoDep,
            Uint8List.fromList(<int>[
              0x00,
              0xA4,
              0x04,
              0x00,
              0x07,
              0xD2,
              0x76,
              0x00,
              0x00,
              0x85,
              0x01,
              0x01,
            ]),
            label: 'apk flow select aid',
            failOnStatus: false,
          );
          final int attempts =
              int.tryParse(_refreshRepeatController.text.trim()) ?? 1;
          final int gapMs =
              int.tryParse(_refreshDelayMsController.text.trim()) ?? 250;
          final bool ok = await _runApkRefreshWithRetries(
            isoDep,
            attempts: attempts,
            gapMs: gapMs,
          );

          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = ok
                ? 'APK refresh flow complete (success response).'
                : 'APK refresh flow ended with error status.';
          });
        } catch (e) {
          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          final bool likelyTagLost = _isLikelyTagLostError(e);
          setState(() {
            _busy = false;
            _status = likelyTagLost
                ? 'APK refresh flow: tag lost during trigger/poll (often means refresh started).'
                : 'APK refresh flow failed: $e';
          });
          _appendLog(
            likelyTagLost
                ? 'APK refresh flow ended with TagLostException (treated as likely refresh start).'
                : 'APK refresh flow failed: $e',
            level: likelyTagLost ? _LogLevel.warning : _LogLevel.error,
          );
        }
      },
    );
  }

  List<Uint8List> _vendorDataFrames(Uint8List payload) {
    const int chunkSize = 780;
    final List<Uint8List> frames = <Uint8List>[];
    int payloadOffset = 0;
    int order = 0;

    while (payloadOffset < payload.length) {
      final int take = math.min(chunkSize, payload.length - payloadOffset);
      final List<int> body = <int>[
        0x7F,
        0xF7,
        0x05,
        0x01,
        0x01,
        0x01,
        order & 0xFF,
      ];
      body.addAll(payload.sublist(payloadOffset, payloadOffset + take));
      if (take < chunkSize) {
        body.addAll(List<int>.filled(chunkSize - take, 0x00));
      }
      body.add(_vendorCrc(body));
      frames.add(Uint8List.fromList(body));

      payloadOffset += take;
      order++;
    }

    return frames;
  }

  void _buildVendorFramesPreview() {
    final Uint8List? payload = _packedFrameBytes;
    if (payload == null || payload.isEmpty) {
      setState(() {
        _status =
            'Pick and process an image first before building vendor frames.';
      });
      return;
    }

    final Uint8List parameter = _vendorExecFrame(0x01);
    final Uint8List status = _vendorExecFrame(0x02);
    final Uint8List refreshFront = _vendorExecFrame(0x03);
    final Uint8List refreshBack = _vendorExecFrame(0x04);
    final Uint8List sendData = _vendorExecFrame(0x05);
    final List<Uint8List> dataFrames = _vendorDataFrames(payload);

    final StringBuffer sb = StringBuffer();
    sb.writeln('Vendor 7FF7 protocol preview');
    sb.writeln('Payload bytes: ${payload.length}');
    sb.writeln(
      'Data frames: ${dataFrames.length} (each ${dataFrames.first.length} bytes)',
    );
    sb.writeln('');
    sb.writeln('Command frames:');
    sb.writeln('PARAM   : ${_hex(parameter)}');
    sb.writeln('STATUS  : ${_hex(status)}');
    sb.writeln('SEND    : ${_hex(sendData)}');
    sb.writeln('REFRESH+: ${_hex(refreshFront)}');
    sb.writeln('REFRESH-: ${_hex(refreshBack)}');
    sb.writeln('');
    sb.writeln('Data frame head/tail sample:');
    sb.writeln('FIRST: ${_hex(dataFrames.first, maxBytes: 28)}');
    sb.writeln('LAST : ${_hex(dataFrames.last, maxBytes: 28)}');

    final String preview = sb.toString().trimRight();
    setState(() {
      _vendorFramePreview = preview;
      _status =
          'Vendor 7FF7 frames built. This is for matching the PC protocol format (not plain APDU).';
    });
    _appendLog('Built vendor 7FF7 preview: dataFrames=${dataFrames.length}.');
  }

  Future<void> _writeTag() async {
    if (_busy) {
      _appendLog(
        'Write request ignored: another write session is already running.',
        level: _LogLevel.warning,
      );
      return;
    }

    final Uint8List? payload = _packedFrameBytes;
    if (payload == null) {
      setState(() {
        _status = 'No processed image available.';
      });
      return;
    }

    final NfcAvailability availability = await NfcManager.instance
        .checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() {
        _status = 'NFC is not available on this device.';
      });
      _appendLog('NFC unavailable: $availability', level: _LogLevel.error);
      return;
    }

    if (_mode == NfcWriteMode.ndef && payload.length > 498) {
      setState(() {
        _status =
            'NDEF mode cannot hold full frame (${payload.length} bytes). Use IsoDep raw mode.';
      });
      return;
    }

    if (payload.length > tagCapacityBytes) {
      if (_useF0D2BlockWrite) {
        _appendLog(
          'Payload (${payload.length} bytes) is expected for F0D2 full-frame mode; ignoring Type4/NDEF capacity hint (~$tagCapacityBytes bytes).',
          level: _LogLevel.info,
        );
      } else {
        _appendLog(
          'Payload (${payload.length} bytes) exceeds detected writable limit (~$tagCapacityBytes bytes).',
          level: _LogLevel.warning,
        );
      }
    }

    if (_mode == NfcWriteMode.isoDepRaw) {
      final String prefixText = _chunkPrefixController.text.trim();
      final Uint8List? testPrefix = _tryHex(prefixText);
      if (testPrefix == null || testPrefix.isEmpty) {
        setState(() {
          _status = 'Invalid chunk APDU prefix hex.';
        });
        return;
      }
    }

    setState(() {
      _busy = true;
      _status = 'Hold your tag near the phone...';
    });
    _appendLog('=== New write attempt ===');
    _appendLog('Mode: ${_mode.name}; payload bytes: ${payload.length}');

    bool completed = false;
    bool discoveryInProgress = false;
    int? pendingResumeBlock;
    bool pendingRefreshOnly = false;
    int rediscoveryAttempts = 0;
    const int maxRediscoveries = 100;

    await NfcManager.instance.startSession(
      pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
      onDiscovered: (NfcTag tag) async {
        if (completed || discoveryInProgress) {
          _appendLog(
            'Ignoring discovered tag event. completed=$completed, discoveryInProgress=$discoveryInProgress',
            level: _LogLevel.info,
          );
          return;
        }

        discoveryInProgress = true;
        rediscoveryAttempts++;
        try {
          final NfcTagAndroid? androidTag = NfcTagAndroid.from(tag);
          _appendLog(
            'Tag discovered (attempt $rediscoveryAttempts). Techs: ${androidTag?.techList.join(', ') ?? 'unknown'}',
          );
          final int resolvedResumeBlock =
              pendingResumeBlock ??
              (int.tryParse(_f0StartBlockController.text.trim()) ?? 0);
          final bool shouldResume =
              rediscoveryAttempts > 1 &&
              resolvedResumeBlock > 0 &&
              _useF0D2BlockWrite &&
              _autoResumeF0FromLastBlock;
          _appendLog(
            'Resume decision: attempt=$rediscoveryAttempts, pendingResumeBlock=${pendingResumeBlock ?? -1}, pendingRefreshOnly=$pendingRefreshOnly, controllerStart=${_f0StartBlockController.text.trim()}, resolvedResumeBlock=$resolvedResumeBlock, shouldResume=$shouldResume',
          );
          if (_mode == NfcWriteMode.ndef) {
            await _writeAsNdef(tag, payload);
          } else {
            await _writeAsIsoDep(
              tag,
              payload,
              isResume: shouldResume,
              resumeBlockOverride: shouldResume ? resolvedResumeBlock : null,
              refreshOnly: pendingRefreshOnly,
            );
          }

          completed = true;
          pendingResumeBlock = null;
          pendingRefreshOnly = false;
          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Write complete.';
          });
          _appendLog('Write complete.', level: _LogLevel.success);
        } catch (e) {
          if (_isRefreshTagLostError(e) &&
              rediscoveryAttempts < maxRediscoveries) {
            pendingRefreshOnly = true;
            _appendLog(
              'Tag lost during refresh stage. Waiting for rediscovery to continue refresh only (attempt $rediscoveryAttempts/$maxRediscoveries).',
              level: _LogLevel.warning,
            );
            if (!mounted) {
              return;
            }
            setState(() {
              _status =
                  'Tag lost during refresh. Reattach to continue refresh...';
            });
            return;
          }

          final int? resumeBlock = _extractF0TagLostBlock(e);
          if (resumeBlock != null &&
              _autoResumeF0FromLastBlock &&
              rediscoveryAttempts < maxRediscoveries) {
            pendingResumeBlock = resumeBlock;
            pendingRefreshOnly = false;
            _f0StartBlockController.text = resumeBlock.toString();
            _appendLog(
              'Resume checkpoint saved: block=$resumeBlock, rediscoveryAttempts=$rediscoveryAttempts/$maxRediscoveries',
              level: _LogLevel.warning,
            );
            if (!mounted) {
              return;
            }
            setState(() {
              _status =
                  'Tag lost at block $resumeBlock. Waiting for reattachment... (attempt $rediscoveryAttempts)';
            });
            _appendLog(
              'Tag lost during F0D2 block $resumeBlock. Session listening for tag rediscovery...',
              level: _LogLevel.warning,
            );
            return;
          }
          if (resumeBlock != null && rediscoveryAttempts >= maxRediscoveries) {
            _appendLog(
              'Max rediscovery attempts reached ($maxRediscoveries). Stopping session.',
              level: _LogLevel.error,
            );
          }

          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Write failed: $e';
          });
          _appendLog('Write failed: $e', level: _LogLevel.error);
        } finally {
          _appendLog('Discovery handler finished. Releasing discovery lock.');
          discoveryInProgress = false;
        }
      },
    );

    // Keep _busy controlled by success/failure branches in the session callback.
  }

  Future<void> _sendFinalCommandsOnly() async {
    final NfcAvailability availability = await NfcManager.instance
        .checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() {
        _status = 'NFC is not available on this device.';
      });
      _appendLog('NFC unavailable: $availability', level: _LogLevel.error);
      return;
    }

    final List<Uint8List> initCommands = _parseHexCommands(
      _initCommandsController.text,
    );
    final List<Uint8List> finalCommands = _parseHexCommands(
      _finalCommandsController.text,
    );

    if (finalCommands.isEmpty) {
      setState(() {
        _status = 'Add one or more Finalize APDUs first.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Hold your tag near the phone for finalize commands...';
    });
    _appendLog('=== Finalize-only run ===');

    await NfcManager.instance.startSession(
      pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
      onDiscovered: (NfcTag tag) async {
        try {
          final IsoDepAndroid? isoDep = IsoDepAndroid.from(tag);
          if (isoDep == null) {
            throw StateError('Tag does not expose IsoDep on Android.');
          }

          for (int i = 0; i < initCommands.length; i++) {
            await _sendApdu(
              isoDep,
              initCommands[i],
              label: 'init ${i + 1}/${initCommands.length}',
            );
          }

          for (int i = 0; i < finalCommands.length; i++) {
            await _sendApdu(
              isoDep,
              finalCommands[i],
              label: 'final ${i + 1}/${finalCommands.length}',
            );
          }

          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Finalize commands complete.';
          });
          _appendLog('Finalize-only run complete.', level: _LogLevel.success);
        } catch (e) {
          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Finalize failed: $e';
          });
          _appendLog('Finalize failed: $e', level: _LogLevel.error);
        }
      },
    );
  }

  Future<void> _runRefreshTester() async {
    final NfcAvailability availability = await NfcManager.instance
        .checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() {
        _status = 'NFC is not available on this device.';
      });
      _appendLog('NFC unavailable: $availability', level: _LogLevel.error);
      return;
    }

    final List<List<Uint8List>> groups = _parseCommandGroups(
      _refreshSequencesController.text,
    );
    if (groups.isEmpty) {
      setState(() {
        _status = 'Add at least one refresh sequence group first.';
      });
      return;
    }

    final int repeats = int.tryParse(_refreshRepeatController.text.trim()) ?? 2;
    final int delayMs =
        int.tryParse(_refreshDelayMsController.text.trim()) ?? 250;

    setState(() {
      _busy = true;
      _status = 'Hold your tag near phone for refresh testing...';
    });
    _appendLog('=== Refresh tester ===');
    _appendLog('Groups=${groups.length}; repeats=$repeats; delayMs=$delayMs');

    await NfcManager.instance.startSession(
      pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
      onDiscovered: (NfcTag tag) async {
        try {
          final IsoDepAndroid? isoDep = IsoDepAndroid.from(tag);
          if (isoDep == null) {
            throw StateError('Tag does not expose IsoDep on Android.');
          }
          await _configureIsoDepSession(isoDep);

          for (int g = 0; g < groups.length; g++) {
            _appendLog('Testing refresh group ${g + 1}/${groups.length}');
            bool groupAnySuccess = false;

            for (int r = 0; r < repeats; r++) {
              _appendLog('Group ${g + 1} run ${r + 1}/$repeats');
              bool allOk = true;
              for (int c = 0; c < groups[g].length; c++) {
                final Uint8List response = await _sendApdu(
                  isoDep,
                  groups[g][c],
                  label: 'refresh g${g + 1} c${c + 1}',
                  failOnStatus: false,
                );
                final int sw = _statusWord(response);
                if (sw != 0x9000 && sw != 0x9100) {
                  allOk = false;
                }
              }
              if (allOk) {
                groupAnySuccess = true;
              }
              if (r < repeats - 1 && delayMs > 0) {
                await Future<void>.delayed(Duration(milliseconds: delayMs));
              }
            }

            _appendLog(
              'Group ${g + 1} result: ${groupAnySuccess ? 'all status OK at least once' : 'non-OK status observed'}',
              level: groupAnySuccess ? _LogLevel.success : _LogLevel.warning,
            );
          }

          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Refresh tester complete. Watch display and check log.';
          });
        } catch (e) {
          await NfcManager.instance.stopSession();
          if (!mounted) {
            return;
          }
          setState(() {
            _busy = false;
            _status = 'Refresh tester failed: $e';
          });
          _appendLog('Refresh tester failed: $e', level: _LogLevel.error);
        }
      },
    );
  }

  Future<void> _writeAsNdef(NfcTag tag, Uint8List payload) async {
    final NdefAndroid? ndef = NdefAndroid.from(tag);
    if (ndef == null) {
      throw StateError('Tag is not NDEF compatible.');
    }
    if (!ndef.isWritable) {
      throw StateError('Tag is read-only.');
    }

    final NdefMessage message = NdefMessage(
      records: <NdefRecord>[
        NdefRecord(
          typeNameFormat: TypeNameFormat.media,
          type: Uint8List.fromList(utf8.encode('application/octet-stream')),
          identifier: Uint8List(0),
          payload: payload,
        ),
      ],
    );

    if (ndef.maxSize < payload.length) {
      throw StateError(
        'Tag max size is ${ndef.maxSize} bytes; payload is ${payload.length} bytes.',
      );
    }

    _appendLog(
      'NDEF write. maxSize=${ndef.maxSize}, payload=${payload.length}',
    );
    await ndef.writeNdefMessage(message);
    _appendLog('NDEF write successful.', level: _LogLevel.success);
  }

  Future<void> _writeAsIsoDep(
    NfcTag tag,
    Uint8List payload, {
    bool isResume = false,
    int? resumeBlockOverride,
    bool refreshOnly = false,
  }) async {
    final IsoDepAndroid? isoDep = IsoDepAndroid.from(tag);
    if (isoDep == null) {
      throw StateError('Tag does not expose IsoDep on Android.');
    }

    if (_isStrictApkCloneActive()) {
      await _writeAsIsoDepApkExact(
        isoDep,
        payload,
        resumeBlockOverride: isResume ? resumeBlockOverride : null,
        refreshOnly: refreshOnly,
      );
      return;
    }

    final List<Uint8List> initCommands = _parseHexCommands(
      _initCommandsController.text,
    );
    final List<Uint8List> finalCommands = _parseHexCommands(
      _finalCommandsController.text,
    );

    final Uint8List chunkPrefix = _tryHex(_chunkPrefixController.text.trim())!;
    final int chunkSize = int.tryParse(_chunkSizeController.text.trim()) ?? 220;
    final int maxChunk = _useF0D2BlockWrite ? 250 : 240;
    if (chunkSize < 1 || chunkSize > maxChunk) {
      throw StateError('Chunk size must be between 1 and $maxChunk.');
    }

    final int maxTx = await isoDep.getMaxTransceiveLength();
    await _configureIsoDepSession(isoDep);
    _appendLog(
      'IsoDep connected. maxTx=$maxTx; chunkSize=$chunkSize; prefix=${_hex(chunkPrefix)}',
    );
    if (!_autoOffsetP1P2 &&
        chunkPrefix.length >= 2 &&
        chunkPrefix[0] == 0x00 &&
        chunkPrefix[1] == 0xD6) {
      _appendLog(
        'Warning: Auto offset is OFF with UPDATE BINARY prefix. All chunks may overwrite the same card address.',
        level: _LogLevel.warning,
      );
    }

    final bool useNlenFramingRequested =
        !_useF0D2BlockWrite && _fitToTagCapacity && _type4NlenFraming;
    bool nlenFramingActive = useNlenFramingRequested;
    if (_useF0D2BlockWrite && (_fitToTagCapacity || _type4NlenFraming)) {
      _appendLog(
        'F0D2 mode active: forcing full-frame path and skipping Type4 NLEN fit framing.',
        level: _LogLevel.warning,
      );
    }
    if (nlenFramingActive) {
      final int maxPayload = tagCapacityBytes - 2;
      if (payload.length > maxPayload) {
        throw StateError(
          'Fit payload is ${payload.length} bytes but max with NLEN header is $maxPayload bytes.',
        );
      }
      final Uint8List clearNlen = _buildChunkApdu(
        chunkPrefix,
        Uint8List.fromList(<int>[0x00, 0x00]),
        offset: 0,
        autoOffsetP1P2: true,
        appendLe: _appendLe,
      );
      final Uint8List response = await _sendApdu(
        isoDep,
        clearNlen,
        label: 'nlen clear',
        failOnStatus: false,
      );
      final int sw = _statusWord(response);
      final bool ok = sw == 0x9000 || sw == 0x9100;
      if (!ok) {
        nlenFramingActive = false;
        _appendLog(
          'NLEN framing unsupported on this tag (SW=${sw.toRadixString(16).padLeft(4, '0').toUpperCase()}). Falling back to raw offset 0 writes.',
          level: _LogLevel.warning,
        );
      }
    }

    if (!isResume) {
      for (int i = 0; i < initCommands.length; i++) {
        await _sendApdu(
          isoDep,
          initCommands[i],
          label: 'init ${i + 1}/${initCommands.length}',
        );
      }
    } else {
      _appendLog(
        'Resuming F0D2 write from saved block (skipping init commands).',
      );
    }

    if (_useF0D2BlockWrite) {
      final String planeText = _f0PlaneController.text.trim();
      final int plane = int.tryParse(planeText, radix: 16) ?? 0;
      final Uint8List effectivePayload =
          (_useApkColorMapping &&
              !_fitToTagCapacity &&
              _apkColorPipeline == _ApkColorPipeline.fourColorPacked)
          ? _applyTxTransforms(payload)
          : payload;
      final List<MapEntry<int, Uint8List>> planePayloads =
          <MapEntry<int, Uint8List>>[
            MapEntry<int, Uint8List>(plane, effectivePayload),
          ];
      if (_packedFramePlane1Bytes != null &&
          _useApkColorMapping &&
          !_fitToTagCapacity &&
          _uploadSecondColorPlane) {
        planePayloads.add(
          MapEntry<int, Uint8List>(plane + 1, _packedFramePlane1Bytes!),
        );
      }
      const int blockSize = 250;
      final int startBlockRaw =
          resumeBlockOverride ??
          (int.tryParse(_f0StartBlockController.text.trim()) ?? 0);
      _appendLog(
        'F0D2 upload entry: isResume=$isResume, resumeBlockOverride=${resumeBlockOverride ?? -1}, controllerStart=${_f0StartBlockController.text.trim()}, startBlockRaw=$startBlockRaw',
      );
      for (
        int planeIndex = 0;
        planeIndex < planePayloads.length;
        planeIndex++
      ) {
        final int planeId = planePayloads[planeIndex].key;
        final Uint8List planeBytes = planePayloads[planeIndex].value;
        final int payloadBlocks = (planeBytes.length / blockSize).ceil();
        final int fixedBlocks =
            int.tryParse(_f0FixedBlockCountController.text.trim()) ?? 0;
        final int blocks = _useF0FixedBlockCount && fixedBlocks > 0
            ? math.max(payloadBlocks, fixedBlocks)
            : payloadBlocks;
        final int startBlock = planeIndex == 0
            ? startBlockRaw.clamp(0, math.max(0, blocks - 1))
            : 0;

        _appendLog(
          'F0D2 plane ${planeId.toRadixString(16).padLeft(2, '0').toUpperCase()} upload. blocks=$blocks, startBlock=$startBlock, startBlockRaw=$startBlockRaw, planeIndex=$planeIndex',
        );

        for (int i = startBlock; i < blocks; i++) {
          final int start = i * blockSize;
          final int end = math.min(start + blockSize, planeBytes.length);
          final List<int> data = List<int>.filled(blockSize, 0x00);
          for (int j = start; j < end; j++) {
            data[j - start] = planeBytes[j];
          }
          final Uint8List cmd = Uint8List.fromList(<int>[
            0xF0,
            0xD2,
            planeId & 0xFF,
            i & 0xFF,
            0xFA,
            ...data,
          ]);
          try {
            await _sendApdu(
              isoDep,
              cmd,
              label:
                  'f0d2 p${planeId.toRadixString(16).padLeft(2, '0').toUpperCase()} block ${i + 1}/$blocks ($start..${end - 1})',
            );
          } catch (e) {
            if (_isLikelyTagLostError(e) && planeIndex == 0) {
              _f0StartBlockController.text = i.toString();
              _appendLog(
                'F0D2 block $i failed with tag-loss. Allowing 500ms for card state stabilization.',
                level: _LogLevel.warning,
              );
              await Future<void>.delayed(const Duration(milliseconds: 500));
              throw StateError('F0D2_TAG_LOST_AT_BLOCK:$i');
            }
            rethrow;
          }
          if (!mounted) {
            continue;
          }
          final double percent = ((i + 1) / blocks) * 100;
          setState(() {
            _status =
                'Uploading F0D2 plane ${planeIndex + 1}/${planePayloads.length} ${percent.toStringAsFixed(1)}%';
          });
        }
      }

      if (_autoResumeF0FromLastBlock) {
        _f0StartBlockController.text = '0';
      }

      for (int i = 0; i < finalCommands.length; i++) {
        await _sendApdu(
          isoDep,
          finalCommands[i],
          label: 'final ${i + 1}/${finalCommands.length}',
        );
      }

      final int settleMs = _parseMs(_postWriteSettleMsController, 0);
      if (settleMs > 0) {
        _appendLog('Pre-refresh settle delay: ${settleMs}ms');
        await Future<void>.delayed(Duration(milliseconds: settleMs));
      }

      if (_autoRunApkRefreshFlow) {
        final int attempts =
            int.tryParse(_refreshRepeatController.text.trim()) ?? 1;
        final int gapMs =
            int.tryParse(_refreshDelayMsController.text.trim()) ?? 250;
        final bool refreshed = await _runApkRefreshWithRetries(
          isoDep,
          attempts: attempts,
          gapMs: gapMs,
        );
        if (!refreshed) {
          _appendLog(
            'Auto APK refresh flow ended without success.',
            level: _LogLevel.warning,
          );
        }
      }
      return;
    }

    int payloadOffset = 0;
    int cardOffset = nlenFramingActive ? 2 : 0;
    int chunkIndex = 0;
    final int totalChunks = (payload.length / chunkSize).ceil();
    while (payloadOffset < payload.length) {
      int currentChunkSize = math.min(
        chunkSize,
        payload.length - payloadOffset,
      );
      bool sent = false;

      while (!sent) {
        final int end = payloadOffset + currentChunkSize;
        final Uint8List chunk = payload.sublist(payloadOffset, end);
        final Uint8List command = _buildChunkApdu(
          chunkPrefix,
          chunk,
          offset: cardOffset,
          autoOffsetP1P2: _autoOffsetP1P2,
          appendLe: _appendLe,
        );

        chunkIndex++;
        final Uint8List response = await _sendApdu(
          isoDep,
          command,
          label:
              'chunk $chunkIndex/$totalChunks payload $payloadOffset..${end - 1} card@$cardOffset (${chunk.length})',
          failOnStatus: false,
        );

        final int sw = _statusWord(response);
        final bool ok = sw == 0x9000 || sw == 0x9100;
        if (ok) {
          payloadOffset = end;
          cardOffset += chunk.length;
          sent = true;
          continue;
        }

        if (sw == 0x6700 && currentChunkSize > 1) {
          final int reduced = math.max(1, currentChunkSize ~/ 2);
          _appendLog(
            'SW=6700 at payloadOffset=$payloadOffset cardOffset=$cardOffset size=$currentChunkSize, retrying with size=$reduced',
            level: _LogLevel.warning,
          );
          currentChunkSize = reduced;
          chunkIndex--;
          continue;
        }

        if (sw == 0x6700) {
          throw StateError(
            'Reached writable boundary near card offset $cardOffset bytes. Tag capacity is far below needed ${payload.length} bytes.',
          );
        }

        throw StateError(
          'APDU failed at payloadOffset $payloadOffset (cardOffset $cardOffset) with status ${sw.toRadixString(16).padLeft(4, '0')}',
        );
      }

      if (!mounted) {
        continue;
      }
      setState(() {
        _status =
            'Uploading ${((payloadOffset / payload.length) * 100).toStringAsFixed(1)}%';
      });
    }

    if (nlenFramingActive) {
      final int nlen = payload.length;
      final Uint8List commitNlen = _buildChunkApdu(
        chunkPrefix,
        Uint8List.fromList(<int>[(nlen >> 8) & 0xFF, nlen & 0xFF]),
        offset: 0,
        autoOffsetP1P2: true,
        appendLe: _appendLe,
      );
      await _sendApdu(isoDep, commitNlen, label: 'nlen commit $nlen');
    }

    for (int i = 0; i < finalCommands.length; i++) {
      await _sendApdu(
        isoDep,
        finalCommands[i],
        label: 'final ${i + 1}/${finalCommands.length}',
      );
    }

    final int settleMs = _parseMs(_postWriteSettleMsController, 0);
    if (settleMs > 0) {
      _appendLog('Post-write settle delay: ${settleMs}ms');
      await Future<void>.delayed(Duration(milliseconds: settleMs));
    }
  }

  Future<void> _writeAsIsoDepApkExact(
    IsoDepAndroid isoDep,
    Uint8List payload, {
    int? resumeBlockOverride,
    bool refreshOnly = false,
  }) async {
    await _configureIsoDepSession(isoDep);
    final int maxTx = await isoDep.getMaxTransceiveLength();
    final int requestedStartBlock = resumeBlockOverride ?? 0;
    _appendLog(
      'APK exact path active. maxTx=$maxTx; payload=${payload.length} bytes; resumeBlockOverride=$requestedStartBlock; refreshOnly=$refreshOnly.',
    );

    const List<List<int>> initCmds = <List<int>>[
      <int>[
        0x00,
        0xA4,
        0x04,
        0x00,
        0x07,
        0xD2,
        0x76,
        0x00,
        0x00,
        0x85,
        0x01,
        0x01,
      ],
      <int>[0x00, 0xD1, 0x00, 0x00, 0x00],
      <int>[0xF0, 0xD8, 0x00, 0x00, 0x05, 0x00, 0x00, 0x00, 0x00, 0x0E],
    ];
    for (int i = 0; i < initCmds.length; i++) {
      await _sendApdu(
        isoDep,
        Uint8List.fromList(initCmds[i]),
        label: 'apk init ${i + 1}/${initCmds.length}',
      );
    }

    const int blockSize = 250;
    const int plane = 0x00;
    final int blocks = (payload.length / blockSize).ceil();
    if (!refreshOnly) {
      final int startBlock = requestedStartBlock.clamp(
        0,
        math.max(0, blocks - 1),
      );
      _appendLog(
        'APK exact F0D2 upload start: blocks=$blocks plane=00 startBlock=$startBlock',
      );
      for (int i = startBlock; i < blocks; i++) {
        final int start = i * blockSize;
        final int end = math.min(start + blockSize, payload.length);
        final List<int> data = List<int>.filled(blockSize, 0x00);
        for (int j = start; j < end; j++) {
          data[j - start] = payload[j];
        }
        final Uint8List cmd = Uint8List.fromList(<int>[
          0xF0,
          0xD2,
          plane,
          i & 0xFF,
          0xFA,
          ...data,
        ]);
        try {
          await _sendApdu(
            isoDep,
            cmd,
            label: 'apk f0d2 block ${i + 1}/$blocks ($start..${end - 1})',
          );
        } catch (e) {
          if (_isLikelyTagLostError(e)) {
            _f0StartBlockController.text = i.toString();
            _appendLog(
              'APK exact tag-loss at block $i. Saving resume checkpoint and waiting for rediscovery.',
              level: _LogLevel.warning,
            );
            throw StateError('F0D2_TAG_LOST_AT_BLOCK:$i');
          }
          rethrow;
        }

        if (mounted) {
          final double percent = ((i + 1) / blocks) * 100;
          setState(() {
            _status = 'Uploading APK exact ${percent.toStringAsFixed(1)}%';
          });
        }
      }
      _appendLog(
        'APK exact upload complete ($blocks blocks). Starting refresh...',
        level: _LogLevel.success,
      );
    } else {
      _appendLog(
        'APK exact refresh-only mode active. Skipping F0D2 upload and retrying refresh trigger.',
        level: _LogLevel.warning,
      );
    }

    final bool refreshed;
    try {
      refreshed = await _apkExactRefreshTrigger(
        isoDep,
        refreshIndex: 0,
        firstBranchUsed: false,
        variantMode85Used: false,
      );
    } catch (e) {
      if (_isLikelyTagLostError(e)) {
        _appendLog(
          'Tag lost during APK exact refresh trigger. Deferring refresh to rediscovery.',
          level: _LogLevel.warning,
        );
        throw StateError('F0D2_REFRESH_TAG_LOST');
      }
      rethrow;
    }

    if (!mounted) {
      return;
    }

    if (!refreshed) {
      _appendLog(
        'APK exact refresh ended without success status.',
        level: _LogLevel.error,
      );
      setState(() {
        _status = 'Write completed but refresh may have partial status.';
      });
    } else {
      _appendLog(
        'APK exact write+refresh complete (full success).',
        level: _LogLevel.success,
      );
      setState(() {
        _status = 'Write complete with full refresh.';
      });
    }
  }

  Future<Uint8List> _sendApdu(
    IsoDepAndroid isoDep,
    Uint8List cmd, {
    required String label,
    bool failOnStatus = true,
  }) async {
    _appendLog('APDU -> $label | ${cmd.length}B | ${_hex(cmd, maxBytes: 24)}');
    Uint8List response;
    int transceiveRetries = 0;
    final bool isF0D2Block = label.contains('f0d2') && label.contains('block');
    final bool isApkF0D2Block = label.contains('apk f0d2 block');
    final bool isApkRefreshTrigger = label.contains('apk exact trigger');
    final int maxTransceiveRetries = isApkF0D2Block
        ? 2
        : (isF0D2Block ? 200 : (isApkRefreshTrigger ? 2 : 20));
    int statusRetries = 0;
    const int maxStatusRetries = 8;
    while (true) {
      try {
        response = await isoDep.transceive(cmd);
        break;
      } on Exception catch (e) {
        final String errText = e.toString();
        final bool isRecoverable =
            _isLikelyTagLostError(e) ||
            errText.contains('Call connect() first') ||
            errText.contains('transceive failed');
        if (isRecoverable && transceiveRetries < maxTransceiveRetries) {
          transceiveRetries++;
          final int waitMs = (isApkRefreshTrigger || isApkF0D2Block)
              ? 300
              : _tagLostRetryDelayMs(label, transceiveRetries);
          _appendLog(
            'APDU <- $label | tag lost/disconnected (retry $transceiveRetries/$maxTransceiveRetries, wait ${waitMs}ms for tag return).',
            level: _LogLevel.warning,
          );
          await Future<void>.delayed(Duration(milliseconds: waitMs));
          await _configureIsoDepSession(isoDep);
          continue;
        }
        _appendLog(
          'APDU <- $label | transceive failed (final): $e',
          level: _LogLevel.error,
        );
        rethrow;
      }
    }

    while (true) {
      if (response.length < 2) {
        _appendLog('APDU <- $label | invalid response (<2 bytes)');
        throw StateError('Invalid APDU response.');
      }

      final int sw1 = response[response.length - 2];
      final int sw2 = response[response.length - 1];
      final Uint8List data = response.length > 2
          ? response.sublist(0, response.length - 2)
          : Uint8List(0);
      final String sw =
          '${sw1.toRadixString(16).padLeft(2, '0').toUpperCase()}${sw2.toRadixString(16).padLeft(2, '0').toUpperCase()}';
      final bool ok =
          (sw1 == 0x90 && sw2 == 0x00) || (sw1 == 0x91 && sw2 == 0x00);

      if (!ok &&
          sw1 == 0x65 &&
          sw2 == 0x02 &&
          statusRetries < maxStatusRetries) {
        statusRetries++;
        final int waitMs = _statusRetryDelayMs(label, statusRetries);
        _appendLog(
          'APDU <- $label | SW=6502, waiting ${waitMs}ms before retry $statusRetries/$maxStatusRetries.',
          level: _LogLevel.warning,
        );
        await Future<void>.delayed(Duration(milliseconds: waitMs));
        await _configureIsoDepSession(isoDep);
        try {
          response = await isoDep.transceive(cmd);
          continue;
        } on Exception catch (e) {
          final String errText = e.toString();
          final bool isRecoverable =
              _isLikelyTagLostError(e) ||
              errText.contains('Call connect() first') ||
              errText.contains('transceive failed');
          if (isRecoverable && transceiveRetries < maxTransceiveRetries) {
            transceiveRetries++;
            final int waitRetryMs = _tagLostRetryDelayMs(
              label,
              transceiveRetries,
            );
            _appendLog(
              'APDU <- $label | tag lost/disconnected during 6502 retry (retry $transceiveRetries/$maxTransceiveRetries, wait ${waitRetryMs}ms for tag return).',
              level: _LogLevel.warning,
            );
            await Future<void>.delayed(Duration(milliseconds: waitRetryMs));
            await _configureIsoDepSession(isoDep);
            continue;
          }
          _appendLog(
            'APDU <- $label | transceive failed (final): $e',
            level: _LogLevel.error,
          );
          rethrow;
        }
      }

      _appendLog(
        'APDU <- $label | ${response.length}B | SW=$sw | DATA=${_hex(data, maxBytes: 24)}',
        level: ok ? _LogLevel.success : _LogLevel.error,
      );
      if (!ok && failOnStatus) {
        throw StateError(
          'APDU failed with status ${sw1.toRadixString(16).padLeft(2, '0')}${sw2.toRadixString(16).padLeft(2, '0')}',
        );
      }
      break;
    }

    final int pacingMs = _parseMs(_apduPacingMsController, 0);
    if (pacingMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: pacingMs));
    }
    return response;
  }

  int _statusWord(Uint8List response) {
    if (response.length < 2) {
      return 0;
    }
    return (response[response.length - 2] << 8) | response[response.length - 1];
  }

  Uint8List _buildChunkApdu(
    Uint8List prefix,
    Uint8List chunk, {
    required int offset,
    required bool autoOffsetP1P2,
    required bool appendLe,
  }) {
    final Uint8List workingPrefix = Uint8List.fromList(prefix);
    if (autoOffsetP1P2 && workingPrefix.length >= 4) {
      workingPrefix[2] = (offset >> 8) & 0xFF;
      workingPrefix[3] = offset & 0xFF;
    }

    final List<int> out = <int>[...workingPrefix, chunk.length, ...chunk];
    if (appendLe) {
      out.add(0x00);
    }
    return Uint8List.fromList(out);
  }

  Uint8List _applyTxTransforms(Uint8List input) {
    if (_isStrictApkCloneActive() || (!_txNibbleSwap && !_txBitReverse)) {
      return input;
    }
    final Uint8List out = Uint8List.fromList(input);
    for (int i = 0; i < out.length; i++) {
      int b = out[i];
      if (_txNibbleSwap) {
        b = ((b & 0x0F) << 4) | ((b & 0xF0) >> 4);
      }
      if (_txBitReverse) {
        b = _reverseByte(b);
      }
      out[i] = b & 0xFF;
    }
    return out;
  }

  int _reverseByte(int value) {
    int v = value & 0xFF;
    v = ((v & 0xF0) >> 4) | ((v & 0x0F) << 4);
    v = ((v & 0xCC) >> 2) | ((v & 0x33) << 2);
    v = ((v & 0xAA) >> 1) | ((v & 0x55) << 1);
    return v & 0xFF;
  }

  List<Uint8List> _parseHexCommands(String input) {
    final List<String> lines = input
        .split(RegExp(r'\r?\n'))
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();

    final List<Uint8List> parsed = <Uint8List>[];
    for (final String line in lines) {
      final Uint8List? bytes = _tryHex(line);
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Invalid hex command line: $line');
      }
      parsed.add(bytes);
    }
    return parsed;
  }

  List<List<Uint8List>> _parseCommandGroups(String input) {
    final List<String> rawGroups = input
        .split(RegExp(r'\r?\n\s*\r?\n'))
        .map((String g) => g.trim())
        .where((String g) => g.isNotEmpty)
        .toList();

    final List<List<Uint8List>> groups = <List<Uint8List>>[];
    for (final String raw in rawGroups) {
      groups.add(_parseHexCommands(raw));
    }
    return groups;
  }

  Uint8List? _tryHex(String text) {
    final String cleaned = text.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.isEmpty || cleaned.length.isOdd) {
      return null;
    }

    final List<int> out = <int>[];
    for (int i = 0; i < cleaned.length; i += 2) {
      final int? byte = int.tryParse(cleaned.substring(i, i + 2), radix: 16);
      if (byte == null) {
        return null;
      }
      out.add(byte);
    }
    return Uint8List.fromList(out);
  }

  void _appendLog(String message, {_LogLevel level = _LogLevel.info}) {
    final String timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final String line = '[$timestamp] $message';
    if (!mounted) {
      return;
    }
    setState(() {
      _nfcLogs.add(_LogEntry(line: line, level: level));
      if (_nfcLogs.length > maxLogLines) {
        _nfcLogs.removeRange(0, _nfcLogs.length - maxLogLines);
      }
    });
  }

  Color _logColor(BuildContext context, _LogLevel level) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    switch (level) {
      case _LogLevel.success:
        return Colors.green.shade700;
      case _LogLevel.warning:
        return scheme.tertiary;
      case _LogLevel.error:
        return scheme.error;
      case _LogLevel.info:
        return Theme.of(context).textTheme.bodySmall?.color ?? scheme.onSurface;
    }
  }

  String _hex(Uint8List bytes, {int maxBytes = 0}) {
    final int limit = maxBytes > 0
        ? math.min(bytes.length, maxBytes)
        : bytes.length;
    final String head = bytes
        .take(limit)
        .map((int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(' ');
    if (limit < bytes.length) {
      return '$head ...';
    }
    return head;
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? packed = _packedFrameBytes;

    return Scaffold(
      appBar: AppBar(title: const Text('LATCH')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            'EPaper NFC Uploader',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool stackButtons = constraints.maxWidth < 420;

              Widget buildActionButton({
                required VoidCallback? onPressed,
                required IconData icon,
                required String label,
              }) {
                return SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onPressed,
                    icon: Icon(icon),
                    label: Text(label),
                  ),
                );
              }

              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    buildActionButton(
                      onPressed: _busy ? null : _pickImage,
                      icon: Icons.photo_library_outlined,
                      label: 'Upload Image',
                    ),
                    const SizedBox(height: 10),
                    buildActionButton(
                      onPressed: _busy || packed == null ? null : _writeTag,
                      icon: Icons.nfc_outlined,
                      label: 'Write NFC',
                    ),
                    const SizedBox(height: 10),
                    buildActionButton(
                      onPressed: _busy || _originalBytes == null
                          ? null
                          : _openPhotoEditor,
                      icon: Icons.edit_outlined,
                      label: 'Edit Image',
                    ),
                  ],
                );
              }

              return Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: buildActionButton(
                          onPressed: _busy ? null : _pickImage,
                          icon: Icons.photo_library_outlined,
                          label: 'Upload Image',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: buildActionButton(
                          onPressed: _busy || packed == null ? null : _writeTag,
                          icon: Icons.nfc_outlined,
                          label: 'Write NFC',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: buildActionButton(
                      onPressed: _busy || _originalBytes == null
                          ? null
                          : _openPhotoEditor,
                      icon: Icons.edit_outlined,
                      label: 'Edit Image',
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(_status),
          const SizedBox(height: 8),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: _frameWidth / _frameHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF101010),
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _previewPngBytes != null
                    ? Image.memory(
                        _previewPngBytes!,
                        filterQuality: FilterQuality.none,
                        fit: BoxFit.contain,
                      )
                    : Container(
                        color: Colors.black,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const <Widget>[
                              Icon(
                                Icons.photo_camera_outlined,
                                color: Colors.white24,
                                size: 48,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Upload image to preview',
                                style: TextStyle(color: Colors.white38),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _PreparedFrame {
  const _PreparedFrame({
    required this.previewPng,
    required this.packed,
    this.packedPlane1,
  });

  final Uint8List previewPng;
  final Uint8List packed;
  final Uint8List? packedPlane1;
}

class EpaperPhotoEditorPage extends StatelessWidget {
  const EpaperPhotoEditorPage({
    super.key,
    required this.sourceBytes,
    required this.targetWidth,
    required this.targetHeight,
  });

  final Uint8List sourceBytes;
  final int targetWidth;
  final int targetHeight;

  double get _epaperAspectRatio => targetWidth / targetHeight;

  @override
  Widget build(BuildContext context) {
    return ProImageEditor.memory(
      sourceBytes,
      callbacks: ProImageEditorCallbacks(
        onImageEditingComplete: (Uint8List bytes) async {
          if (!context.mounted) {
            return;
          }
          Navigator.of(context).pop(bytes);
        },
        onCloseEditor: (_) {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        },
      ),
      configs: ProImageEditorConfigs(
        mainEditor: const MainEditorConfigs(
          tools: <SubEditorMode>[
            SubEditorMode.paint,
            SubEditorMode.text,
            SubEditorMode.cropRotate,
            SubEditorMode.tune,
            SubEditorMode.filter,
            SubEditorMode.emoji,
            SubEditorMode.sticker,
          ],
        ),
        cropRotateEditor: CropRotateEditorConfigs(
          tools: const <CropRotateTool>[
            CropRotateTool.rotate,
            CropRotateTool.flip,
            CropRotateTool.aspectRatio,
            CropRotateTool.reset,
          ],
          initAspectRatio: _epaperAspectRatio,
          aspectRatios: <AspectRatioItem>[
            AspectRatioItem(
              text: 'E-paper ${targetWidth}x$targetHeight',
              value: _epaperAspectRatio,
            ),
          ],
        ),
        stickerEditor: StickerEditorConfigs(builder: _buildStickerPicker),
      ),
    );
  }

  Widget _buildStickerPicker(
    void Function(WidgetLayer widget) setLayer,
    ScrollController scrollController,
  ) {
    const List<String> stickers = <String>[
      '⭐',
      '✅',
      '🔥',
      '⚡',
      '📌',
      '💡',
      '🎯',
      '📦',
      '💳',
      '📷',
      '🧾',
      '🚚',
    ];

    return GridView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 72,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: stickers.length,
      itemBuilder: (BuildContext context, int index) {
        final String emoji = stickers[index];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setLayer(
              WidgetLayer(
                widget: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 34)),
                ),
              ),
            );
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 28)),
            ),
          ),
        );
      },
    );
  }
}

img.Image _resizeToCover(
  img.Image source,
  int targetW,
  int targetH, {
  img.Interpolation interpolation = img.Interpolation.cubic,
}) {
  final double srcAspect = source.width / source.height;
  final double targetAspect = targetW / targetH;

  int cropW = source.width;
  int cropH = source.height;
  int offsetX = 0;
  int offsetY = 0;

  if (srcAspect > targetAspect) {
    cropW = (source.height * targetAspect).round();
    offsetX = (source.width - cropW) ~/ 2;
  } else {
    cropH = (source.width / targetAspect).round();
    offsetY = (source.height - cropH) ~/ 2;
  }

  final img.Image cropped = img.copyCrop(
    source,
    x: offsetX,
    y: offsetY,
    width: cropW,
    height: cropH,
  );

  return img.copyResize(
    cropped,
    width: targetW,
    height: targetH,
    interpolation: interpolation,
  );
}

_PreparedFrame _prepareMonochromeFrame(
  img.Image source, {
  required double threshold,
  required bool invert,
  required bool dither,
  required bool columnMajor,
  required bool lsbFirst,
}) {
  final int w = source.width;
  final int h = source.height;

  final List<double> luminance = List<double>.filled(w * h, 0);

  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final img.Pixel p = source.getPixel(x, y);
      final double l = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      luminance[y * w + x] = l;
    }
  }

  final Uint8List packed = Uint8List((w * h) ~/ 8);
  final img.Image preview = img.Image(width: w, height: h);

  if (dither) {
    final List<double> d = List<double>.from(luminance);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final int idx = y * w + x;
        final double oldValue = d[idx];
        final double newValue = oldValue < threshold ? 0 : 255;
        final double error = oldValue - newValue;
        d[idx] = newValue;

        if (x + 1 < w) {
          d[idx + 1] += error * 7 / 16;
        }
        if (y + 1 < h && x > 0) {
          d[idx + w - 1] += error * 3 / 16;
        }
        if (y + 1 < h) {
          d[idx + w] += error * 5 / 16;
        }
        if (y + 1 < h && x + 1 < w) {
          d[idx + w + 1] += error * 1 / 16;
        }
      }
    }

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final int idx = y * w + x;
        bool black = d[idx] < threshold;
        if (invert) {
          black = !black;
        }
        final int packedIndex = columnMajor ? (x * h + y) : idx;
        _writePackedBit(packed, packedIndex, black, lsbFirst: lsbFirst);
        preview.setPixelRgb(
          x,
          y,
          black ? 0 : 255,
          black ? 0 : 255,
          black ? 0 : 255,
        );
      }
    }
  } else {
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final int idx = y * w + x;
        bool black = luminance[idx] < threshold;
        if (invert) {
          black = !black;
        }
        final int packedIndex = columnMajor ? (x * h + y) : idx;
        _writePackedBit(packed, packedIndex, black, lsbFirst: lsbFirst);
        preview.setPixelRgb(
          x,
          y,
          black ? 0 : 255,
          black ? 0 : 255,
          black ? 0 : 255,
        );
      }
    }
  }

  final Uint8List previewPng = Uint8List.fromList(img.encodePng(preview));
  return _PreparedFrame(previewPng: previewPng, packed: packed);
}

_PreparedFrame _prepareApkColorFrame(
  img.Image source, {
  required double threshold,
  required bool dither,
  required _ApkScanMode scanMode,
  required _AccentColor accentColor,
  required _ApkColorPipeline pipeline,
  required bool photoPreserve,
  required int codeWhite,
  required int codeBlack,
  required int codeRed,
  required int codeYellow,
}) {
  final int w = source.width;
  final int h = source.height;
  final List<int> plane0Bits = List<int>.filled(w * h, 0);
  final List<int> plane1Bits = List<int>.filled(w * h, 0);
  final List<int> code4 = List<int>.filled(w * h, 0);
  final img.Image preview = img.Image(width: w, height: h);

  bool isBlueUiTone(int r, int g, int b) {
    final double luma = 0.299 * r + 0.587 * g + 0.114 * b;
    return b > 90 && b > r + 20 && b > g + 15 && luma > 70;
  }

  int nearestPalette(int r, int g, int b) {
    // 0=white, 1=black, 2=accent
    if (isBlueUiTone(r, g, b)) {
      // Panel has no blue channel; render blue UI areas as white instead of black.
      return 0;
    }

    final double luma = 0.299 * r + 0.587 * g + 0.114 * b;
    if (luma < threshold * 0.65) {
      return 1;
    }

    if (accentColor == _AccentColor.red) {
      final bool strongRed = r > 95 && r > g + 35 && r > b + 35;
      if (strongRed) {
        return 2;
      }
      return 0;
    }

    final bool strongYellow =
        r > 110 && g > 100 && b < 120 && (r - g).abs() < 95;
    if (strongYellow) {
      return 2;
    }
    return 0;
  }

  int nearest4Palette(int r, int g, int b) {
    if (isBlueUiTone(r, g, b)) {
      // Avoid blue app backgrounds collapsing into black after quantization.
      return 0;
    }

    if (!photoPreserve) {
      // Strict APK BMPConverterUtil.findNearestColor behavior.
      // Class indices used by this app: 0=white, 1=black, 2=red, 3=yellow.
      const List<List<int>> palette = <List<int>>[
        <int>[255, 255, 255],
        <int>[0, 0, 0],
        <int>[255, 0, 0],
        <int>[255, 255, 0],
      ];

      int best = 0;
      int bestDist = 195076;
      for (int i = 0; i < palette.length; i++) {
        final int dr = r - palette[i][0];
        final int dg = g - palette[i][1];
        final int db = b - palette[i][2];
        final int dist = (dr * dr) + (dg * dg) + (db * db);
        if (dist < bestDist) {
          bestDist = dist;
          best = i;
        }
      }
      return best;
    }

    // Photo-preserving mode: reduce red/yellow flooding on skin/neutral tones.
    const List<List<int>> palette = <List<int>>[
      <int>[255, 255, 255],
      <int>[0, 0, 0],
      <int>[220, 35, 35],
      <int>[225, 190, 25],
    ];

    final double luma = 0.299 * r + 0.587 * g + 0.114 * b;
    if (luma < threshold * 0.58) {
      return 1;
    }

    int best = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < palette.length; i++) {
      final double dr = (r - palette[i][0]).toDouble();
      final double dg = (g - palette[i][1]).toDouble();
      final double db = (b - palette[i][2]).toDouble();
      final double dist = (0.95 * dr * dr) + (1.2 * dg * dg) + (0.9 * db * db);
      if (dist < bestDist) {
        bestDist = dist;
        best = i;
      }
    }
    return best;
  }

  int mapCodeFromClass(int cls) {
    switch (cls) {
      case 1:
        return codeBlack;
      case 2:
        return codeRed;
      case 3:
        return codeYellow;
      default:
        return codeWhite;
    }
  }

  void paintPreviewFromOutputCode(int x, int y, int outputCode) {
    // Panel decode on this tag profile: 0=black, 1=white, 2=yellow, 3=red.
    switch (outputCode & 0x03) {
      case 0:
        preview.setPixelRgb(x, y, 0, 0, 0);
        break;
      case 1:
        preview.setPixelRgb(x, y, 255, 255, 255);
        break;
      case 2:
        preview.setPixelRgb(x, y, 255, 255, 0);
        break;
      default:
        preview.setPixelRgb(x, y, 255, 0, 0);
    }
  }

  if (pipeline == _ApkColorPipeline.fourColorPacked) {
    if (dither) {
      final List<double> rr = List<double>.filled(w * h, 0);
      final List<double> gg = List<double>.filled(w * h, 0);
      final List<double> bb = List<double>.filled(w * h, 0);
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final int idx = y * w + x;
          final img.Pixel p = source.getPixel(x, y);
          rr[idx] = p.r.toDouble();
          gg[idx] = p.g.toDouble();
          bb[idx] = p.b.toDouble();
        }
      }

      const List<List<double>> pal = <List<double>>[
        <double>[255, 255, 255],
        <double>[0, 0, 0],
        <double>[255, 0, 0],
        <double>[255, 255, 0],
      ];

      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final int idx = y * w + x;
          final int cls = nearest4Palette(
            rr[idx].round().clamp(0, 255),
            gg[idx].round().clamp(0, 255),
            bb[idx].round().clamp(0, 255),
          );
          final int outputCode = mapCodeFromClass(cls);
          code4[idx] = outputCode;
          paintPreviewFromOutputCode(x, y, outputCode);

          final double er = rr[idx] - pal[cls][0];
          final double eg = gg[idx] - pal[cls][1];
          final double eb = bb[idx] - pal[cls][2];

          if (x + 1 < w) {
            final int i1 = idx + 1;
            rr[i1] += er * 7 / 16;
            gg[i1] += eg * 7 / 16;
            bb[i1] += eb * 7 / 16;
          }
          if (y + 1 < h && x > 0) {
            final int i2 = idx + w - 1;
            rr[i2] += er * 3 / 16;
            gg[i2] += eg * 3 / 16;
            bb[i2] += eb * 3 / 16;
          }
          if (y + 1 < h) {
            final int i3 = idx + w;
            rr[i3] += er * 5 / 16;
            gg[i3] += eg * 5 / 16;
            bb[i3] += eb * 5 / 16;
          }
          if (y + 1 < h && x + 1 < w) {
            final int i4 = idx + w + 1;
            rr[i4] += er * 1 / 16;
            gg[i4] += eg * 1 / 16;
            bb[i4] += eb * 1 / 16;
          }
        }
      }
    } else {
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final int idx = y * w + x;
          final img.Pixel p = source.getPixel(x, y);
          final int cls = nearest4Palette(
            p.r.toInt(),
            p.g.toInt(),
            p.b.toInt(),
          );
          final int outputCode = mapCodeFromClass(cls);
          code4[idx] = outputCode;
          paintPreviewFromOutputCode(x, y, outputCode);
        }
      }
    }
  } else {
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final int idx = y * w + x;
        final img.Pixel p = source.getPixel(x, y);
        final int cls = nearestPalette(p.r.toInt(), p.g.toInt(), p.b.toInt());
        final int whiteCode = 0;
        final int blackCode = 3;
        final int accentCode = 2;
        final int colorCode = cls == 1
            ? blackCode
            : (cls == 2 ? accentCode : whiteCode);

        plane0Bits[idx] = colorCode > 1 ? 1 : 0;
        plane1Bits[idx] = (colorCode & 0x01);

        if (cls == 1) {
          preview.setPixelRgb(x, y, 0, 0, 0);
          code4[idx] = codeBlack;
        } else if (cls == 2) {
          if (accentColor == _AccentColor.red) {
            preview.setPixelRgb(x, y, 255, 0, 0);
          } else {
            preview.setPixelRgb(x, y, 255, 255, 0);
          }
          code4[idx] = accentColor == _AccentColor.red ? codeRed : codeYellow;
        } else {
          preview.setPixelRgb(x, y, 255, 255, 255);
          code4[idx] = codeWhite;
        }
      }
    }
  }

  if (pipeline == _ApkColorPipeline.fourColorPacked) {
    final Uint8List packed = scanMode == _ApkScanMode.vertical
        ? _apk4ColorVerticalPack(code4, w, h)
        : _apk4ColorHorizontalPack(code4, w, h);
    final Uint8List previewPng4 = Uint8List.fromList(img.encodePng(preview));
    return _PreparedFrame(previewPng: previewPng4, packed: packed);
  }

  final Uint8List plane0 = scanMode == _ApkScanMode.vertical
      ? _apkColorVerticalScanPack(plane0Bits, w, h)
      : _apkColorHorizontalScanPack(plane0Bits, w, h);
  final Uint8List plane1 = scanMode == _ApkScanMode.vertical
      ? _apkColorVerticalScanPack(plane1Bits, w, h)
      : _apkColorHorizontalScanPack(plane1Bits, w, h);

  final Uint8List previewPng = Uint8List.fromList(img.encodePng(preview));
  return _PreparedFrame(
    previewPng: previewPng,
    packed: plane0,
    packedPlane1: plane1,
  );
}

Uint8List _apk4ColorHorizontalPack(List<int> codes, int width, int height) {
  final int pad = (8 - (width % 8)) % 8;
  final List<int> linear = <int>[];
  for (int y = 0; y < height; y++) {
    final int firstX = width - 1;
    for (int x = width - 1; x >= 0; x--) {
      linear.add(codes[y * width + x] & 0x03);
      if (x == firstX) {
        for (int p = 0; p < pad; p++) {
          linear.add(0);
        }
      }
    }
  }
  return _pack4ColorLinear(linear);
}

Uint8List _apk4ColorVerticalPack(List<int> codes, int width, int height) {
  final int pad = (8 - (height % 8)) % 8;
  final List<int> linear = <int>[];
  for (int x = 0; x < width; x++) {
    for (int y = 0; y < height; y++) {
      linear.add(codes[y * width + x] & 0x03);
    }
    for (int p = 0; p < pad; p++) {
      linear.add(0);
    }
  }
  return _pack4ColorLinear(linear);
}

Uint8List _pack4ColorLinear(List<int> linearCodes) {
  final int outLen = (linearCodes.length / 4).ceil();
  final Uint8List out = Uint8List(outLen);
  int src = 0;
  for (int i = 0; i < outLen; i++) {
    final int c0 = src < linearCodes.length ? linearCodes[src++] & 0x03 : 0;
    final int c1 = src < linearCodes.length ? linearCodes[src++] & 0x03 : 0;
    final int c2 = src < linearCodes.length ? linearCodes[src++] & 0x03 : 0;
    final int c3 = src < linearCodes.length ? linearCodes[src++] & 0x03 : 0;
    out[i] = ((c0 << 6) | (c1 << 4) | (c2 << 2) | c3) & 0xFF;
  }
  return out;
}

Uint8List _apkColorHorizontalScanPack(List<int> bits, int width, int height) {
  final int pad = (8 - (width % 8)) % 8;
  final List<int> linear = <int>[];
  for (int y = 0; y < height; y++) {
    final int firstX = width - 1;
    for (int x = width - 1; x >= 0; x--) {
      linear.add(bits[y * width + x] & 0x01);
      if (x == firstX) {
        for (int p = 0; p < pad; p++) {
          linear.add(0);
        }
      }
    }
  }
  return _packBitLinearMsb(linear);
}

Uint8List _apkColorVerticalScanPack(List<int> bits, int width, int height) {
  final int pad = (8 - (height % 8)) % 8;
  final List<int> linear = <int>[];
  for (int x = 0; x < width; x++) {
    for (int y = 0; y < height; y++) {
      linear.add(bits[y * width + x] & 0x01);
    }
    for (int p = 0; p < pad; p++) {
      linear.add(0);
    }
  }
  return _packBitLinearMsb(linear);
}

Uint8List _packBitLinearMsb(List<int> linearBits) {
  final int outLen = (linearBits.length / 8).ceil();
  final Uint8List out = Uint8List(outLen);
  int src = 0;
  for (int i = 0; i < outLen; i++) {
    int b = 0;
    for (int k = 0; k < 8; k++) {
      final int bit = src < linearBits.length ? linearBits[src] : 0;
      b |= (bit & 0x01) << (7 - k);
      src++;
    }
    out[i] = b;
  }
  return out;
}

void _writePackedBit(
  Uint8List packed,
  int pixelIndex,
  bool black, {
  required bool lsbFirst,
}) {
  if (!black) {
    return;
  }

  final int byteIndex = pixelIndex >> 3;
  final int bitIndex = lsbFirst ? (pixelIndex & 7) : (7 - (pixelIndex & 7));
  packed[byteIndex] |= (1 << bitIndex);
}
