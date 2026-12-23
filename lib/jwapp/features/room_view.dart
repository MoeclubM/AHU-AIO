import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../adaptive_dropdown.dart';
import '../../adaptive_ui.dart';
import '../../miuix/adaptive_top_app_bar.dart';
import '../api/getroom.dart';
import '../models/room_model.dart';
import '../../globals.dart' as globals;

/// 空闲教室查询。
///
/// 与原始教务 Web 对齐：
/// 1. 校区 / 建筑走 `room/place/*`；
/// 2. 课节用 `room/system/course-units`（官方 1–13 节）；
/// 3. 教室列表 POST `room/place/rooms`，**按日期分页拉取**（服务端
///    `buildingId` 筛选无效，客户端过滤）；
/// 4. 占用来自响应内嵌 `roomOccupationInfoVms`，按 HHMM 与课节重叠判定。
class RoomPage extends StatefulWidget {
  final bool embed;
  final bool loadOnStart;
  const RoomPage({super.key, this.embed = false, this.loadOnStart = true});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  List<CampusModel> _campuses = [];
  List<BuildingModel> _buildings = [];
  List<CourseUnit> _units = [];
  List<RoomModel> _allRooms = [];
  List<RoomModel> _rooms = [];

  CampusModel? _selectedCampus;
  BuildingModel? _selectedBuilding;
  CourseUnit? _focusUnit;

  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  DateTime _date = DateTime.now();
  bool _isLoading = false;
  bool _isLoadingMeta = false;
  bool _hasQueried = false;
  String? _error;
  String? _semesterLabel;
  final _searchFieldKey = GlobalKey();
  bool _searchFocused = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.loadOnStart) _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (_searchFocused) _revealSearchField();
  }

  void _revealSearchField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_searchFocused ||
          View.of(context).viewInsets.bottom == 0) {
        return;
      }
      final fieldContext = _searchFieldKey.currentContext;
      if (fieldContext != null) {
        Scrollable.ensureVisible(
          fieldContext,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_date);

  Future<void> _bootstrap() async {
    setState(() {
      _isLoadingMeta = true;
      _error = null;
    });
    try {
      await Future.wait([_loadSemester(), _loadUnits()]);
      await _loadCampuses();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoadingMeta = false);
    }
  }

  Future<void> _loadSemester() async {
    final token = globals.idToken ?? '';
    try {
      final data = await RoomApi.getCurrentSemester(token);
      final dynamic inner = data['data'];
      final Map<String, dynamic> map = inner is Map
          ? Map<String, dynamic>.from(inner)
          : Map<String, dynamic>.from(data);
      final String name =
          map['nameZh']?.toString() ??
          map['name']?.toString() ??
          (map['schoolYear'] != null
              ? '${map['schoolYear']} ${map['season'] ?? ''}'
              : '');
      if (name.isNotEmpty) _semesterLabel = name;
    } catch (_) {
      // 学期信息失败不阻断查询。
    }
  }

  Future<void> _loadUnits() async {
    final list = await RoomApi.getCourseUnits(globals.idToken ?? '');
    final units =
        list
            .map(
              (e) => CourseUnit.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .where((u) => u.startTime > 0 && u.name.isNotEmpty)
            .toList()
          ..sort((a, b) => a.indexNo.compareTo(b.indexNo));
    if (!mounted) return;
    setState(() {
      _units = units;
      final now = DateTime.now();
      final clock = now.hour * 100 + now.minute;
      _focusUnit = units.isEmpty
          ? null
          : units.firstWhere(
              (unit) => unit.endTime > clock,
              orElse: () => units.last,
            );
    });
  }

  Future<void> _loadCampuses() async {
    final list = await RoomApi.getCampuses(globals.idToken ?? '');
    final campuses = list
        .map((e) => CampusModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (!mounted) return;
    setState(() {
      _campuses = campuses;
      _selectedCampus = campuses.isNotEmpty ? campuses.first : null;
    });
    if (_selectedCampus != null) {
      await _loadBuildings(_selectedCampus!.id);
    }
  }

  Future<void> _loadBuildings(String campusId) async {
    final list = await RoomApi.getBuildings(
      globals.idToken ?? '',
      campusAssoc: campusId,
    );
    final buildings = list
        .map((e) => BuildingModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (!mounted) return;
    setState(() {
      _buildings = buildings;
      _selectedBuilding = null;
      _rooms = [];
      _allRooms = [];
      _hasQueried = false;
    });
  }

  Future<void> _searchRooms() async {
    if (_isLoading || _isLoadingMeta) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      if (_units.isEmpty) await _loadUnits();
      final raw = await RoomApi.fetchRoomsPaged(
        globals.idToken ?? '',
        date: _dateKey,
        pageSize: 500,
      );
      final all = raw
          .map((e) => RoomModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _allRooms = all;
        _hasQueried = true;
        _rooms = _applyFilters(all);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  List<RoomModel> _applyFilters(List<RoomModel> source) {
    return filterCampusRooms(
      source,
      campus: _selectedCampus,
      building: _selectedBuilding,
      buildings: _buildings,
      query: _searchQuery,
    );
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
      _rooms = _applyFilters(_allRooms);
    });
  }

  Future<void> _selectCampus(CampusModel campus) async {
    if (_isLoading || _isLoadingMeta) return;
    setState(() {
      _selectedCampus = campus;
      _selectedBuilding = null;
      _buildings = [];
      _rooms = [];
      _allRooms = [];
      _hasQueried = false;
      _isLoadingMeta = true;
      _error = null;
    });
    try {
      await _loadBuildings(campus.id);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoadingMeta = false);
    }
  }

  Future<void> _pickDate() async {
    if (_isLoading || _isLoadingMeta) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final DateTime? picked = await showCampusDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 1),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = picked;
        _rooms = [];
        _allRooms = [];
        _hasQueried = false;
      });
      // 日期变了需要重新拉占用。
      await _searchRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CampusScaffold(
      appBar: widget.embed
          ? null
          : AdaptiveTopAppBar(
              title: const Text('空闲教室查询'),
              actions: [
                AdaptiveIconButton(
                  onPressed: _isLoading ? null : _searchRooms,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
      body: CustomScrollView(
        key: const PageStorageKey('room-query-scroll'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        slivers: [
          SliverToBoxAdapter(child: _buildFilterSection()),
          if (_isLoading || _isLoadingMeta)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CampusProgress()),
              ),
            )
          else if (_error != null)
            SliverToBoxAdapter(child: _buildErrorWidget())
          else
            _buildRoomsSliver(),
          SliverToBoxAdapter(
            child: SizedBox(height: adaptiveBottomPadding(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSection() {
    return AdaptiveCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_semesterLabel != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '当前学期：$_semesterLabel',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Row(
            children: [
              Icon(Icons.location_on, color: Colors.green.shade600, size: 20),
              const SizedBox(width: 8),
              const Text('校区', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: AdaptiveDropdown<CampusModel>(
                  value: _selectedCampus,
                  hint: '选择校区',
                  isExpanded: true,
                  items: _campuses
                      .map(
                        (campus) => AdaptiveDropdownItem<CampusModel>(
                          value: campus,
                          label: campus.name,
                        ),
                      )
                      .toList(),
                  onChanged: _isLoading || _isLoadingMeta
                      ? null
                      : (campus) {
                          if (campus != null) _selectCampus(campus);
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.business, color: Colors.green.shade600, size: 20),
              const SizedBox(width: 8),
              const Text('建筑', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: AdaptiveDropdown<BuildingModel>(
                  value: _selectedBuilding,
                  hint: '全部建筑',
                  isExpanded: true,
                  items: [
                    const AdaptiveDropdownItem<BuildingModel>(
                      value: null,
                      label: '全部建筑',
                    ),
                    for (final b in _buildings)
                      AdaptiveDropdownItem<BuildingModel>(
                        value: b,
                        label: b.name,
                      ),
                  ],
                  onChanged: _isLoading || _isLoadingMeta
                      ? null
                      : (building) {
                          setState(() {
                            _selectedBuilding = building;
                            _rooms = _applyFilters(_allRooms);
                          });
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.calendar_today,
                color: Colors.green.shade600,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text('日期', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: CampusTap(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _isLoading || _isLoadingMeta ? null : _pickDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(_dateKey),
                  ),
                ),
              ),
            ],
          ),
          if (_units.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.schedule, color: Colors.green.shade600, size: 20),
                const SizedBox(width: 8),
                const Text('课节', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                Expanded(
                  child: AdaptiveDropdown<CourseUnit>(
                    value: _focusUnit,
                    hint: '查看该节空闲',
                    isExpanded: true,
                    items: _units
                        .map(
                          (u) => AdaptiveDropdownItem<CourseUnit>(
                            value: u,
                            label: u.display,
                          ),
                        )
                        .toList(),
                    onChanged: (u) => setState(() => _focusUnit = u),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Focus(
            key: _searchFieldKey,
            onFocusChange: (focused) {
              _searchFocused = focused;
              if (focused) _revealSearchField();
            },
            child: SuperSearchField(
              controller: _searchController,
              hintText: '教室名称 / 编号',
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _searchRooms(),
            ),
          ),
          const SizedBox(height: 12),
          AdaptivePrimaryButton(
            minimumSize: const Size(80, 44),
            onPressed: _isLoading || _isLoadingMeta ? null : _searchRooms,
            icon: const Icon(Icons.search),
            child: const Text('查询空闲教室'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: AdaptiveTextButton(
              onPressed: _showFilterDialog,
              child: const Text('查询说明'),
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    showAdaptiveAppDialog(
      context: context,
      builder: (context) => AdaptiveAlertDialog(
        title: const Text('查询说明'),
        content: const Text(
          '服务端暂不支持按楼/容量过滤教室列表。\n'
          '应用会：\n'
          '1. 按日期获取教室占用；\n'
          '2. 按校区、建筑与名称筛选；\n'
          '3. 将所选课节的空闲教室排在前面。\n\n'
          '虚拟和停用教室已自动排除。',
        ),
        actions: [
          AdaptiveTextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              '查询失败',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            AdaptivePrimaryButton(
              minimumSize: const Size(120, 40),
              onPressed: _bootstrap,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomsSliver() {
    if (_rooms.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.meeting_room_outlined,
                size: 64,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 16),
              Text(
                !_hasQueried ? '选择筛选条件后查询' : '没有匹配的教室',
                style: const TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '日期：$_dateKey',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            ],
          ),
        ),
      );
    }

    // 有聚焦课节时：优先展示该节空闲教室。
    final List<RoomModel> display;
    final CourseUnit? unit = _focusUnit;
    if (unit != null) {
      display = [
        ..._rooms.where((r) => !r.isOccupiedAt(unit)),
        ..._rooms.where((r) => r.isOccupiedAt(unit)),
      ];
    } else {
      display = _rooms;
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      sliver: SliverList.builder(
        itemCount: display.length,
        itemBuilder: (context, index) => _buildRoomCard(display[index], unit),
      ),
    );
  }

  Widget _buildRoomCard(RoomModel room, CourseUnit? focus) {
    final List<CourseUnit> free = room.freeUnits(_units);
    final bool freeNow = focus == null
        ? room.isFreeDay
        : !room.isOccupiedAt(focus);
    final String statusText;
    if (focus != null) {
      statusText = freeNow ? '${focus.label}空闲' : '${focus.label}占用';
    } else {
      statusText = room.isFreeDay ? '当日空闲' : '当日有课';
    }

    return AdaptiveCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: freeNow
                        ? Colors.green.shade100
                        : Colors.red.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.meeting_room,
                    color: freeNow
                        ? Colors.green.shade600
                        : Colors.red.shade600,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        [
                          if (room.code.isNotEmpty) room.code,
                          if (room.campusName.isNotEmpty) room.campusName,
                          if (room.floor.isNotEmpty) '楼层 ${room.floor}',
                          if (room.capacity > 0) '容量 ${room.capacity}',
                        ].join(' | '),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: freeNow ? Colors.green : Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (focus != null && room.hasOccupation) ...[
              const SizedBox(height: 12),
              const Text(
                '占用活动：',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              for (final occ in room.occupations.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${_hhmm(occ.startTime)}-${_hhmm(occ.endTime)}  ${occ.activityName}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                ),
            ] else if (free.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                focus == null ? '空闲课节：' : '其他空闲课节：',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final u in free.take(6))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Text(
                        u.display,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.green.shade700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _hhmm(int v) {
    final int h = v ~/ 100;
    final int m = v % 100;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
}

/// 搜索框（不依赖 ks_widgets，保持 feature 自洽）。
class SuperSearchField extends StatelessWidget {
  const SuperSearchField({
    super.key,
    required this.controller,
    this.hintText = '搜索',
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return CampusInput(
      controller: controller,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            if (value.text.isEmpty) return const SizedBox.shrink();
            return AdaptiveIconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: '清空',
              onPressed: () {
                controller.clear();
                onChanged?.call('');
              },
            );
          },
        ),
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: scheme.primary, width: 1.2),
        ),
      ),
    );
  }
}
