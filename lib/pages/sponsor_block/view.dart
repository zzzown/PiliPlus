import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/server_node.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/pages/setting/slide_color_picker.dart';
import 'package:PiliPlus/utils/filtering_text.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/sponsor_block_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class SponsorBlockPage extends StatefulWidget {
  const SponsorBlockPage({super.key});

  @override
  State<SponsorBlockPage> createState() => _SponsorBlockPageState();
}

class _SponsorBlockPageState extends State<SponsorBlockPage> {
  final _url = 'https://github.com/BilibiliSponsorBlock/plugin';
  final _textController = TextEditingController();
  double _blockLimit = Pref.blockLimit;
  final _blockSettings = Pref.blockSettings;
  final List<Color> _blockColor = Pref.blockColor;
  String _userId = Pref.blockUserID;
  bool _blockToast = Pref.blockToast;
  String _blockServer = SponsorBlock.blockServer;
  bool _autoFallback = SponsorBlock.autoFallback;
  List<String> _backupServers = SponsorBlock.backupServers;
  bool _blockTrack = Pref.blockTrack;
  final _serverStatus = Rxn<bool>();
  final _activeFallbackServer = RxnString(SponsorBlock.activeFallbackServer);
  final _userInfo = LoadingState<UserInfo>.loading().obs;

  Box setting = GStorage.setting;

  @override
  void initState() {
    super.initState();
    _checkServerStatus();
    _getUserInfo();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _checkServerStatus() async {
    final res = await SponsorBlock.uptimeStatus();
    if (!mounted) return;
    _serverStatus.value = res.isSuccess;
    _activeFallbackServer.value = SponsorBlock.activeFallbackServer;
  }

  Future<void> _getUserInfo() async {
    final res = await SponsorBlock.userInfo(const [
      'viewCount',
      'minutesSaved',
      'segmentCount',
    ], userId: _userId);
    if (!mounted) return;
    _userInfo.value = res;
    _activeFallbackServer.value = SponsorBlock.activeFallbackServer;
  }

  Widget _blockLimitItem(
    ThemeData theme,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Builder(
    builder: (context) {
      return ListTile(
        dense: true,
        onTap: () {
          _textController.text = _blockLimit.toString();
          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: Text('最短片段时长', style: titleStyle),
              content: TextFormField(
                keyboardType: const .numberWithOptions(decimal: true),
                controller: _textController,
                autofocus: true,
                decoration: const InputDecoration(suffixText: 's'),
                inputFormatters: FilteringText.decimal,
              ),
              actions: [
                TextButton(
                  onPressed: Get.back,
                  child: Text(
                    '取消',
                    style: TextStyle(color: theme.colorScheme.outline),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    try {
                      _blockLimit = double.parse(_textController.text);
                      Get.back();
                      setting.put(SettingBoxKey.blockLimit, _blockLimit);
                      (context as Element).markNeedsBuild();
                    } catch (e) {
                      SmartDialog.showToast(e.toString());
                    }
                  },
                  child: const Text('确定'),
                ),
              ],
            ),
          );
        },
        title: Text('最短片段时长', style: titleStyle),
        subtitle: Text(
          '忽略短于此时长的片段',
          style: subTitleStyle,
        ),
        trailing: Text(
          '${_blockLimit}s',
          style: const TextStyle(fontSize: 13),
        ),
      );
    },
  );

  Widget _aboutItem(TextStyle titleStyle, TextStyle subTitleStyle) => ListTile(
    dense: true,
    title: Text('关于空降助手', style: titleStyle),
    subtitle: Text(_url, style: subTitleStyle),
    onTap: () => PageUtils.launchURL(_url),
  );

  Widget _userIdItem(
    ThemeData theme,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Builder(
    builder: (context) {
      return ListTile(
        dense: true,
        title: Text('用户ID', style: titleStyle),
        subtitle: Text(_userId, style: subTitleStyle),
        onTap: () {
          final key = GlobalKey<FormFieldState<String>>();
          _textController.text = _userId;
          showDialog(
            context: context,
            builder: (_) {
              return AlertDialog(
                title: Text('用户ID', style: titleStyle),
                content: TextFormField(
                  key: key,
                  minLines: 1,
                  maxLines: 4,
                  autofocus: true,
                  controller: _textController,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\d]+')),
                  ],
                  decoration: const InputDecoration(errorMaxLines: 2),
                  validator: (value) {
                    if ((value?.length ?? -1) < 30) {
                      return '用户ID要求至少为30个字符长度的纯字符串';
                    }
                    return null;
                  },
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Get.back();
                      _userId = Digest(
                        List.generate(16, (_) => Utils.random.nextInt(256)),
                      ).toString();
                      setting.put(SettingBoxKey.blockUserID, _userId);
                      (context as Element).markNeedsBuild();
                    },
                    child: const Text('随机'),
                  ),
                  TextButton(
                    onPressed: Get.back,
                    child: Text(
                      '取消',
                      style: TextStyle(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (key.currentState?.validate() == true) {
                        Get.back();
                        _userId = _textController.text;
                        setting.put(SettingBoxKey.blockUserID, _userId);
                        (context as Element).markNeedsBuild();
                      }
                    },
                    child: const Text('确定'),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );

  Widget _blockToastItem(TextStyle titleStyle) => Builder(
    builder: (context) {
      void update() {
        _blockToast = !_blockToast;
        setting.put(SettingBoxKey.blockToast, _blockToast);
        (context as Element).markNeedsBuild();
      }

      return ListTile(
        dense: true,
        onTap: update,
        title: Text(
          '显示跳过Toast',
          style: titleStyle,
        ),
        trailing: Transform.scale(
          alignment: Alignment.centerRight,
          scale: 0.8,
          child: Switch(
            value: _blockToast,
            onChanged: (val) => update(),
          ),
        ),
      );
    },
  );

  Widget _blockTrackItem(
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Builder(
    builder: (context) {
      void update() {
        _blockTrack = !_blockTrack;
        setting.put(SettingBoxKey.blockTrack, _blockTrack);
        (context as Element).markNeedsBuild();
      }

      return ListTile(
        dense: true,
        onTap: update,
        title: Text(
          '跳过次数统计跟踪',
          style: titleStyle,
        ),
        subtitle: Text(
          // from origin extension
          '此功能追踪您跳过了哪些片段，让用户知道他们提交的片段帮助了多少人。同时点赞会作为依据，确保垃圾信息不会污染数据库。在您每次跳过片段时，我们都会向服务器发送一条消息。希望大家开启此项设置，以便得到更准确的统计数据。:)',
          style: subTitleStyle,
        ),
        trailing: Transform.scale(
          alignment: Alignment.centerRight,
          scale: 0.8,
          child: Switch(
            value: _blockTrack,
            onChanged: (val) => update(),
          ),
        ),
      );
    },
  );

  Widget _blockUserInfo(
    ThemeData theme,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Obx(
    () {
      return ListTile(
        dense: true,
        onTap: () {
          _userInfo.value = LoadingState.loading();
          _getUserInfo();
        },
        title: Text(
          '您的信息',
          style: titleStyle,
        ),
        subtitle: switch (_userInfo.value) {
          Loading() => const SizedBox.shrink(),
          Success<UserInfo>(:final response) => Text(
            response.toString(),
            style: subTitleStyle,
          ),
          Error(:final errMsg) => Text(
            errMsg ?? '服务器错误',
            style: subTitleStyle.copyWith(color: theme.colorScheme.error),
          ),
        },
      );
    },
  );

  Widget _blockServerItem(
    ThemeData theme,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Builder(
    builder: (context) {
      return ListTile(
        dense: true,
        onTap: () {
          _textController.text = _blockServer;
          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: Text('服务器地址', style: titleStyle),
              content: TextFormField(
                keyboardType: TextInputType.url,
                controller: _textController,
                autofocus: true,
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    Get.back();
                    await SponsorBlock.setPrimaryServer(
                      HttpString.sponsorBlockBaseUrl,
                    );
                    if (!mounted) return;
                    setState(() {
                      _blockServer = SponsorBlock.blockServer;
                      _backupServers = SponsorBlock.backupServers;
                      _serverStatus.value = null;
                      _activeFallbackServer.value = null;
                    });
                    _checkServerStatus();
                    _getUserInfo();
                  },
                  child: const Text('重置'),
                ),
                TextButton(
                  onPressed: Get.back,
                  child: Text(
                    '取消',
                    style: TextStyle(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final normalized = SponsorBlockUtils.normalizeServer(
                      _textController.text,
                    );
                    if (!SponsorBlockUtils.isValidServer(normalized)) {
                      SmartDialog.showToast(
                        '请输入有效的服务器地址（需以 http:// 或 https:// 开头）',
                      );
                      return;
                    }
                    Get.back();
                    await SponsorBlock.setPrimaryServer(normalized);
                    if (!mounted) return;
                    setState(() {
                      _blockServer = SponsorBlock.blockServer;
                      _backupServers = SponsorBlock.backupServers;
                      _serverStatus.value = null;
                      _activeFallbackServer.value = null;
                    });
                    _checkServerStatus();
                    _getUserInfo();
                  },
                  child: const Text('确定'),
                ),
              ],
            ),
          );
        },
        title: Text(
          '服务器地址',
          style: titleStyle,
        ),
        subtitle: Text(
          _blockServer,
          style: subTitleStyle,
        ),
      );
    },
  );

  Widget _autoFallbackItem(TextStyle titleStyle, TextStyle subTitleStyle) {
    Future<void> toggle() async {
      final next = !_autoFallback;
      await SponsorBlock.setAutoFallback(next);
      if (!mounted) return;
      setState(() {
        _autoFallback = next;
        _activeFallbackServer.value = SponsorBlock.activeFallbackServer;
      });
      _serverStatus.value = null;
      _checkServerStatus();
    }

    return ListTile(
      dense: true,
      onTap: toggle,
      title: Text('自动故障转移', style: titleStyle),
      subtitle: Text(
        '主节点异常或维护时自动切换至可用备用节点',
        style: subTitleStyle,
      ),
      trailing: Transform.scale(
        alignment: Alignment.centerRight,
        scale: 0.8,
        child: Switch(
          value: _autoFallback,
          onChanged: (_) => toggle(),
        ),
      ),
    );
  }

  Widget _backupServersItem(TextStyle titleStyle, TextStyle subTitleStyle) =>
      ListTile(
        dense: true,
        onTap: _openServerSpeedtestSheet,
        title: Text('备用节点与测速', style: titleStyle),
        subtitle: Text(
          '已配置 ${_backupServers.length} 个优先备用节点 · 支持同步社区节点与实时测速',
          style: subTitleStyle,
        ),
        trailing: const Icon(Icons.chevron_right, size: 20),
      );

  void _openServerSpeedtestSheet() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) => _SponsorBlockServerSheet(
        primaryServer: _blockServer,
        backupServers: _backupServers,
        onPrimaryChanged: (server, backups) {
          if (!mounted) return;
          setState(() {
            _blockServer = server;
            _backupServers = backups;
            _serverStatus.value = null;
            _activeFallbackServer.value = null;
          });
          _checkServerStatus();
          _getUserInfo();
        },
        onBackupsChanged: (backups) {
          if (!mounted) return;
          setState(() {
            _backupServers = backups;
          });
        },
      ),
    );
  }

  Widget _serverStatusItem(
    ThemeData theme,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) => Obx(
    () {
      String status;
      Color? color;
      switch (_serverStatus.value) {
        case null:
          status = '——';
        case true:
          status = '正常';
          color = theme.colorScheme.primary;
        case false:
          status = '错误';
          color = theme.colorScheme.error;
      }
      final activeFallback = _activeFallbackServer.value;
      return ListTile(
        dense: true,
        onTap: () {
          SponsorBlock.resetFallbackState();
          _serverStatus.value = null;
          _activeFallbackServer.value = null;
          _checkServerStatus();
        },
        title: Text('服务器状态', style: titleStyle),
        subtitle: activeFallback != null
            ? Text(
                '主节点异常，当前自动使用备用节点：$activeFallback',
                style: subTitleStyle.copyWith(
                  color: theme.colorScheme.tertiary,
                ),
              )
            : null,
        trailing: Text(
          status,
          style: TextStyle(fontSize: 13, color: color),
        ),
      );
    },
  );

  void onSelectColor(
    BuildContext context,
    int index,
    Color color,
    Pair<SegmentType, SkipType> item,
  ) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        clipBehavior: Clip.hardEdge,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        title: Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'Color Picker ',
                style: TextStyle(fontSize: 15),
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Container(
                  height: 10,
                  width: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
                style: const TextStyle(fontSize: 13, height: 1),
              ),
              TextSpan(
                text: ' ${item.first.title}',
                style: const TextStyle(fontSize: 13, height: 1),
              ),
            ],
          ),
        ),
        content: SlideColorPicker(
          color: color,
          showResetBtn: true,
          onChanged: (Color? color) {
            _blockColor[index] = color ?? item.first.color;
            setting.put(
              SettingBoxKey.blockColor,
              _blockColor
                  .map((item) => item.toARGB32().toRadixString(16).substring(2))
                  .toList(),
            );
            (context as Element).markNeedsBuild();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    const titleStyle = TextStyle(fontSize: 15);

    final subTitleStyle = TextStyle(
      fontSize: 13,
      color: theme.colorScheme.outline,
    );

    final divider = Divider(
      height: 1,
      color: theme.colorScheme.outline.withValues(alpha: 0.1),
    );

    final sliverDivider = SliverToBoxAdapter(child: divider);

    final dividerL = SliverToBoxAdapter(
      child: Divider(
        thickness: 16,
        color: theme.colorScheme.outline.withValues(alpha: 0.1),
      ),
    );

    return SimpleScaffold(
      appBar: AppBar(title: const Text('空降助手')),
      body: CustomScrollView(
        slivers: [
          dividerL,
          SliverToBoxAdapter(
            child: _serverStatusItem(theme, titleStyle, subTitleStyle),
          ),
          dividerL,
          SliverToBoxAdapter(
            child: _blockLimitItem(theme, titleStyle, subTitleStyle),
          ),
          sliverDivider,
          SliverToBoxAdapter(child: _blockToastItem(titleStyle)),
          sliverDivider,
          SliverToBoxAdapter(child: _blockTrackItem(titleStyle, subTitleStyle)),
          sliverDivider,
          SliverToBoxAdapter(
            child: _blockUserInfo(theme, titleStyle, subTitleStyle),
          ),
          dividerL,
          SliverList.separated(
            itemCount: _blockSettings.length,
            itemBuilder: (context, index) =>
                _buildItem(theme, index, _blockSettings[index]),
            separatorBuilder: (context, index) => divider,
          ),
          dividerL,
          SliverToBoxAdapter(
            child: _userIdItem(theme, titleStyle, subTitleStyle),
          ),
          sliverDivider,
          SliverToBoxAdapter(
            child: _blockServerItem(theme, titleStyle, subTitleStyle),
          ),
          sliverDivider,
          SliverToBoxAdapter(
            child: _autoFallbackItem(titleStyle, subTitleStyle),
          ),
          sliverDivider,
          SliverToBoxAdapter(
            child: _backupServersItem(titleStyle, subTitleStyle),
          ),
          dividerL,
          SliverToBoxAdapter(child: _aboutItem(titleStyle, subTitleStyle)),
          dividerL,
          SliverToBoxAdapter(
            child: SizedBox(
              height: 55 + MediaQuery.viewPaddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(
    ThemeData theme,
    int index,
    Pair<SegmentType, SkipType> item,
  ) {
    return Builder(
      builder: (context) {
        Color color = _blockColor[index];
        final isDisable = item.second == SkipType.disable;
        return ListTile(
          dense: true,
          enabled: item.second != SkipType.disable,
          onTap: () => onSelectColor(context, index, color, item),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(
                        height: 10,
                        width: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                      style: const TextStyle(fontSize: 14, height: 1),
                    ),
                    TextSpan(
                      text: ' ${item.first.title}',
                      style: const TextStyle(fontSize: 14, height: 1),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (btnContext) {
                  return PopupMenuButton<SkipType>(
                    initialValue: item.second,
                    onSelected: (e) {
                      final updateItem = isDisable || e == SkipType.disable;
                      item.second = e;
                      setting.put(
                        SettingBoxKey.blockSettings,
                        _blockSettings.map((e) => e.second.index).toList(),
                      );
                      if (updateItem) {
                        (context as Element).markNeedsBuild();
                      } else {
                        (btnContext as Element).markNeedsBuild();
                      }
                    },
                    itemBuilder: (context) => SkipType.values
                        .map(
                          (item) => PopupMenuItem<SkipType>(
                            value: item,
                            child: Text(item.label),
                          ),
                        )
                        .toList(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text.rich(
                        style: TextStyle(
                          height: 1,
                          fontSize: 14,
                          color: isDisable
                              ? theme.colorScheme.outline.withValues(
                                  alpha: 0.7,
                                )
                              : theme.colorScheme.secondary,
                        ),
                        strutStyle: const StrutStyle(
                          height: 1,
                          leading: 0,
                          fontSize: 14,
                        ),
                        TextSpan(
                          children: [
                            TextSpan(text: item.second.label),
                            WidgetSpan(
                              alignment: .middle,
                              child: Icon(
                                size: 14,
                                MdiIcons.unfoldMoreHorizontal,
                                color: isDisable
                                    ? theme.colorScheme.outline.withValues(
                                        alpha: 0.7,
                                      )
                                    : theme.colorScheme.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          subtitle: Text(
            item.first.description,
            style: TextStyle(
              fontSize: 12,
              color: isDisable ? null : theme.colorScheme.outline,
            ),
          ),
        );
      },
    );
  }
}

class _SponsorBlockServerSheet extends StatefulWidget {
  final String primaryServer;
  final List<String> backupServers;
  final void Function(String primaryServer, List<String> backupServers)
  onPrimaryChanged;
  final ValueChanged<List<String>> onBackupsChanged;

  const _SponsorBlockServerSheet({
    required this.primaryServer,
    required this.backupServers,
    required this.onPrimaryChanged,
    required this.onBackupsChanged,
  });

  @override
  State<_SponsorBlockServerSheet> createState() =>
      _SponsorBlockServerSheetState();
}

class _SponsorBlockServerSheetState extends State<_SponsorBlockServerSheet> {
  final _customController = TextEditingController();
  late String _primaryServer = widget.primaryServer;
  late List<String> _backupServers = List<String>.of(widget.backupServers);
  late SponsorBlockServerCatalog _catalog = SponsorBlock.getCachedCatalog();
  final Map<String, SponsorBlockProbeResult> _probeResults =
      <String, SponsorBlockProbeResult>{};
  bool _isSyncing = false;
  bool _isProbing = false;

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _syncCatalog() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      final fetched = await SponsorBlock.fetchServerCatalog();
      if (!mounted) return;
      setState(() => _catalog = fetched);
      if (fetched.source == 'online') {
        final dateHint = fetched.updatedAt.isNotEmpty
            ? '（更新于 ${fetched.updatedAt}）'
            : '';
        SmartDialog.showToast(
          '已同步 ${fetched.servers.length} 个社区节点$dateHint',
        );
      } else {
        SmartDialog.showToast('在线清单同步失败，当前使用本地清单');
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _runSpeedtest() async {
    if (_isProbing) return;
    final urls = SponsorBlockUtils.sanitizeServerList([
      _primaryServer,
      ..._backupServers,
      ..._catalog.servers.map((node) => node.url),
    ]);
    if (urls.isEmpty) return;

    setState(() {
      _isProbing = true;
      _probeResults.clear();
    });

    try {
      await SponsorBlock.probeServers(
        urls,
        onProgress: (url, result) {
          if (!mounted) return;
          setState(() => _probeResults[url] = result);
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isProbing = false);
      }
    }
  }

  Future<void> _selectPrimary(String url) async {
    await SponsorBlock.setPrimaryServer(url);
    if (!mounted) return;
    final nextPrimary = SponsorBlock.blockServer;
    final nextBackups = SponsorBlock.backupServers;
    _primaryServer = nextPrimary;
    _backupServers = nextBackups;
    widget.onPrimaryChanged(nextPrimary, nextBackups);
    Navigator.of(context).pop();
    SmartDialog.showToast('已将主服务器切换为 $nextPrimary');
  }

  Future<void> _toggleBackup(String url) async {
    final normalized = SponsorBlockUtils.normalizeServer(url);
    if (normalized == _primaryServer) {
      SmartDialog.showToast('当前节点已是主服务器');
      return;
    }

    final next = List<String>.of(_backupServers);
    final added = !next.contains(normalized);
    if (added) {
      next.add(normalized);
    } else {
      next.remove(normalized);
    }

    await SponsorBlock.setBackupServers(next);
    if (!mounted) return;
    final saved = SponsorBlock.backupServers;
    setState(() => _backupServers = saved);
    widget.onBackupsChanged(saved);
    SmartDialog.showToast(added ? '已加入优先备用节点' : '已移出优先备用节点');
  }

  Future<void> _showAddBackupDialog() async {
    _customController.clear();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('添加备用节点', style: TextStyle(fontSize: 16)),
        content: TextFormField(
          controller: _customController,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://example.com',
            labelText: '节点地址',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final normalized = SponsorBlockUtils.normalizeServer(
                _customController.text,
              );
              if (!SponsorBlockUtils.isValidServer(normalized) ||
                  SponsorBlockUtils.legacyDefaultServers.contains(normalized)) {
                SmartDialog.showToast('请输入有效的服务器地址（需以 http:// 或 https:// 开头）');
                return;
              }
              if (normalized == _primaryServer) {
                SmartDialog.showToast('该地址已是当前主服务器');
                return;
              }
              final next = [..._backupServers, normalized];
              await SponsorBlock.setBackupServers(next);
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!mounted) return;
              final saved = SponsorBlock.backupServers;
              setState(() => _backupServers = saved);
              widget.onBackupsChanged(saved);
              SmartDialog.showToast('已添加备用节点');
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  List<SponsorBlockServerNode> _sortedNodes() {
    final nodes = List<SponsorBlockServerNode>.of(_catalog.servers);
    if (_probeResults.isEmpty) return nodes;

    nodes.sort((a, b) {
      final ra = _probeResults[a.url];
      final rb = _probeResults[b.url];
      final rankA = ra == null ? 1 : (ra.isAvailable ? 0 : 2);
      final rankB = rb == null ? 1 : (rb.isAvailable ? 0 : 2);
      if (rankA != rankB) return rankA.compareTo(rankB);
      if (rankA == 0) {
        final scoreA = ra!.scoreMs;
        final scoreB = rb!.scoreMs;
        if (scoreA != scoreB) return scoreA.compareTo(scoreB);
      }
      return 0;
    });
    return nodes;
  }

  Widget _buildTag(ThemeData theme, String label, {Color? color}) {
    final fg = color ?? theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: fg.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          label,
          style: TextStyle(fontSize: 11, color: fg),
        ),
      ),
    );
  }

  Widget _buildProbeStatus(ThemeData theme, String url) {
    final result = _probeResults[url];
    if (result == null) {
      if (_isProbing) {
        return const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      }
      return Text(
        '未测速',
        style: TextStyle(fontSize: 12, color: theme.colorScheme.outline),
      );
    }
    if (result.isAvailable) {
      return Text(
        '${result.segmentsLatencyMs}ms',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
        ),
      );
    }
    return Text(
      result.errorReason ?? '不可用',
      style: TextStyle(fontSize: 12, color: theme.colorScheme.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sortedNodes = _sortedNodes();
    final recommended = _isProbing
        ? null
        : SponsorBlockUtils.pickRecommendedNode(_catalog.servers, _probeResults);
    final recommendedProbe = recommended != null
        ? _probeResults[recommended.url]
        : null;
    final catalogSourceLabel = switch (_catalog.source) {
      'online' => '在线',
      'cache' => '缓存',
      _ => '内置',
    };

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '备用节点与测速',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '清单：$catalogSourceLabel ${_catalog.servers.length} 节点'
                        '${_catalog.updatedAt.isNotEmpty ? ' · ${_catalog.updatedAt}' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '打开测速网页',
                  onPressed: () =>
                      PageUtils.launchURL(SponsorBlockUtils.speedtestPageUrl),
                  icon: const Icon(Icons.open_in_new, size: 20),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _isProbing ? null : _runSpeedtest,
                  child: Text(_isProbing ? '测速中…' : '一键测速'),
                ),
                FilledButton.tonal(
                  onPressed: _isSyncing ? null : _syncCatalog,
                  child: Text(_isSyncing ? '同步中…' : '同步清单'),
                ),
                TextButton.icon(
                  onPressed: _showAddBackupDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('添加备用'),
                ),
              ],
            ),
          ),
          if (recommended != null && recommendedProbe != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '推荐最快可用节点（${recommendedProbe.segmentsLatencyMs}ms）',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              recommended.url,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: () => _selectPrimary(recommended.url),
                        child: const Text('一键切换'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_backupServers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '已选优先备用节点（${_backupServers.length}，点击设为主节点）',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _backupServers.map((url) {
                      final probe = _probeResults[url];
                      final label = probe != null && probe.isAvailable
                          ? '$url (${probe.segmentsLatencyMs}ms)'
                          : url;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => _selectPrimary(url),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  6,
                                  4,
                                  6,
                                ),
                                child: Text(
                                  label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => _toggleBackup(url),
                              child: const Padding(
                                padding: EdgeInsets.fromLTRB(2, 6, 8, 6),
                                child: Icon(Icons.close, size: 15),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Divider(
            height: 1,
            color: theme.colorScheme.outline.withValues(alpha: 0.15),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: sortedNodes.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                color: theme.colorScheme.outline.withValues(alpha: 0.1),
              ),
              itemBuilder: (context, index) {
                final node = sortedNodes[index];
                final isPrimary = node.url == _primaryServer;
                final isBackup = _backupServers.contains(node.url);

                return ListTile(
                  dense: true,
                  onTap: () => _selectPrimary(node.url),
                  title: Text(
                    node.url,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                      color: isPrimary ? theme.colorScheme.primary : null,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (isPrimary)
                          _buildTag(
                            theme,
                            '当前主节点',
                            color: theme.colorScheme.primary,
                          ),
                        _buildTag(
                          theme,
                          node.roleLabel,
                          color: node.isPrimary
                              ? theme.colorScheme.secondary
                              : null,
                        ),
                        if (node.ipStackLabel.isNotEmpty)
                          _buildTag(
                            theme,
                            node.ipStackLabel,
                            color: node.isIpv6Only
                                ? theme.colorScheme.tertiary
                                : null,
                          ),
                        if (node.region.isNotEmpty)
                          _buildTag(theme, node.region),
                        if (node.modeLabel.isNotEmpty)
                          _buildTag(
                            theme,
                            node.modeLabel,
                            color: node.isReadOnly
                                ? theme.colorScheme.error
                                : null,
                          ),
                        if (node.providerName.isNotEmpty)
                          _buildTag(theme, node.providerName),
                      ],
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildProbeStatus(theme, node.url),
                      IconButton(
                        tooltip: isBackup ? '移出优先备用' : '设为优先备用',
                        onPressed: isPrimary
                            ? null
                            : () => _toggleBackup(node.url),
                        icon: Icon(
                          isBackup ? Icons.star : Icons.star_border,
                          size: 20,
                          color: isBackup
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
