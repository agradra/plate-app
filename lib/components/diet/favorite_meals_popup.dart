import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../models/favorite_folder.dart';
import '../../models/favorite_meal.dart';
import '../../services/app_logger.dart';
import '../../state/favorite_meal_controller.dart';
import '../../state/popup_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../common/icons/folder_plus_corner_icon.dart';
import '../common/plate_confirm_dialog.dart';
import 'favorites/favorite_folder_dialog.dart';
import '../common/plate_popup.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';
import 'favorites/favorite_bottom_action_bar.dart';
import 'favorites/favorite_context_menu.dart';
import 'favorites/favorite_drag_overlay.dart';
import 'favorites/favorite_list_sections.dart';
import 'favorites/favorite_tiles.dart';

/// 즐겨찾기 식단 목록 및 폴더 관리 팝업 본문
/// - 탭: 즉시 오늘 식단에 추가
/// - 좌/우 스와이프: 즐겨찾기 삭제
/// - 꾹 누르기(정지): 일반 모드 -> 선택·수정·삭제 메뉴 / 선택 모드 -> 선택 항목 일괄 삭제
/// - 꾹 누른 채 이동: 폴더 위로 드래그해 이동 또는 식단 위치 드래그로 순서 변경
class FavoriteMealsPopup extends StatefulWidget {
  const FavoriteMealsPopup({
    super.key,
    required this.controller,
    required this.settings,
    required this.onSelectFavorite,
    required this.onAddNewFavorite,
    required this.onEditFavorite,
    required this.onClose,
  });

  final FavoriteMealController controller;
  final DietSettings settings;
  final Future<void> Function(FavoriteMeal favorite) onSelectFavorite;
  final void Function(String? folderId) onAddNewFavorite;
  final void Function(FavoriteMeal favorite) onEditFavorite;
  final VoidCallback onClose;

  @override
  State<FavoriteMealsPopup> createState() => _FavoriteMealsPopupState();
}

class _FavoriteMealsPopupState extends State<FavoriteMealsPopup>
    with SingleTickerProviderStateMixin {
  final FolderPlusCornerIconController _folderIconController =
      FolderPlusCornerIconController();
  late final AnimationController _slideController;
  late final CurvedAnimation _slideCurve;

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _folderHeaderKey = GlobalKey();
  final Map<String, GlobalKey> _folderKeys = {};
  final Map<String, GlobalKey> _itemKeys = {};

  String? _activeFolderId;
  String? _displayedFolderId;
  PlatePopupController? _popupController;
  bool _isSubmitting = false;

  // 다중 선택 모드 상태
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};

  // 꾹 누르기 / 드래그 / 인라인 드롭다운 상태
  bool _isLongPressHeld = false;
  bool _isDragging = false;
  bool _isHoveringFolderOut = false;
  double _draggedItemHeight = 72.0;
  double _dragListOriginY = 0.0;
  Offset? _dragStartGlobal;
  final ValueNotifier<Offset?> _dragCurrentGlobal =
      ValueNotifier<Offset?>(null);
  List<String> _draggingIds = const [];
  FavoriteMeal? _longPressAnchorFav;
  FavoriteFolder? _longPressAnchorFolder;
  FavoriteMeal? _contextMenuFav;
  FavoriteFolder? _contextMenuFolder;
  Offset? _contextMenuAnchorGlobal;
  String? _hoveredFolderId;
  int? _dropTargetIndex;
  int? _folderDropTargetIndex;

  GlobalKey _keyForFolder(String id) =>
      _folderKeys.putIfAbsent(id, () => GlobalKey());

  GlobalKey _keyForItem(String id) =>
      _itemKeys.putIfAbsent(id, () => GlobalKey());

  FavoriteFolder? _resolveFolder(String? folderId) {
    if (folderId == null) return null;
    for (final folder in widget.controller.folders) {
      if (folder.id == folderId) return folder;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            _activeFolderId == null &&
            _displayedFolderId != null &&
            mounted) {
          setState(() => _displayedFolderId = null);
        }
      });
    _slideCurve = CurvedAnimation(
      parent: _slideController,
      curve: AppMotion.standardCurve,
    );
    widget.controller.addListener(_handleControllerUpdate);
  }

  @override
  void didUpdateWidget(covariant FavoriteMealsPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_handleControllerUpdate);
      widget.controller.addListener(_handleControllerUpdate);
      _handleControllerUpdate();
    }
  }

  void _handleControllerUpdate() {
    final validFolderIds = widget.controller.folders.map((f) => f.id).toSet();
    final validMealIds = widget.controller.favorites.map((m) => m.id).toSet();
    _folderKeys.removeWhere((id, _) => !validFolderIds.contains(id));
    _itemKeys.removeWhere((id, _) => !validMealIds.contains(id));
    final prevSelectedLen = _selectedIds.length;
    _selectedIds.removeWhere((id) => !validMealIds.contains(id));
    var shouldRebuild = _selectedIds.length != prevSelectedLen;

    if (_contextMenuFav != null && !validMealIds.contains(_contextMenuFav!.id)) {
      _contextMenuFav = null;
      _contextMenuAnchorGlobal = null;
      shouldRebuild = true;
    }
    if (_contextMenuFolder != null &&
        !validFolderIds.contains(_contextMenuFolder!.id)) {
      _contextMenuFolder = null;
      _contextMenuAnchorGlobal = null;
      shouldRebuild = true;
    }
    if (shouldRebuild && mounted) {
      setState(() {});
    }

    if (_activeFolderId != null && !validFolderIds.contains(_activeFolderId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _activeFolderId != null &&
            _resolveFolder(_activeFolderId) == null) {
          _closeFolder();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextController = PlatePopupScope.maybeOf(context);
    if (!identical(_popupController, nextController)) {
      _popupController?.clearBackHandler(_handleSystemBack);
      _popupController = nextController;
      _popupController?.setBackHandler(_handleSystemBack);
    }
  }

  bool _handleSystemBack() {
    if (_contextMenuFav != null || _contextMenuFolder != null) {
      _dismissContextMenu();
      return true;
    }
    if (_activeFolderId != null) {
      _closeFolder();
      return true;
    }
    if (_isSelectionMode) {
      _exitSelectionMode();
      return true;
    }
    return false;
  }

  void _dismissContextMenu() {
    if (_contextMenuFav == null && _contextMenuFolder == null) return;
    setState(() {
      _contextMenuFav = null;
      _contextMenuFolder = null;
      _contextMenuAnchorGlobal = null;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerUpdate);
    _popupController?.clearBackHandler(_handleSystemBack);
    _slideCurve.dispose();
    _slideController.dispose();
    _dragCurrentGlobal.dispose();
    super.dispose();
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _handleMoveSelectedHere() async {
    final existingIds = widget.controller.favorites.map((e) => e.id).toSet();
    final mealIds = _selectedIds.where(existingIds.contains).toList();
    if (mealIds.isEmpty) {
      _exitSelectionMode();
      return;
    }
    final targetFolder = _resolveFolder(_activeFolderId);
    await widget.controller.moveFavoritesToFolder(
      mealIds: mealIds,
      folderId: targetFolder?.id,
    );
    if (!mounted) return;
    _exitSelectionMode();
    if (targetFolder != null) {
      PlateToast.success(
        mealIds.length > 1
            ? '${mealIds.length}개 항목을 ${targetFolder.name} 폴더로 이동'
            : '${targetFolder.name} 폴더로 이동됨',
      );
    } else {
      PlateToast.success(
        mealIds.length > 1
            ? '${mealIds.length}개 항목을 폴더 밖으로 이동'
            : '폴더 밖으로 이동됨',
      );
    }
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _handleSelect(FavoriteMeal fav) async {
    if (_isSelectionMode) {
      _toggleSelection(fav.id);
      return;
    }
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await widget.onSelectFavorite(fav);
      if (mounted) {
        widget.onClose();
      }
    } catch (e) {
      AppLogger.error('즐겨찾기 식단 추가 실패: $e');
      PlateToast.error('식단을 추가하지 못했습니다');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _openFolder(FavoriteFolder folder) {
    setState(() {
      _contextMenuFav = null;
      _contextMenuFolder = null;
      _contextMenuAnchorGlobal = null;
      _activeFolderId = folder.id;
      _displayedFolderId = folder.id;
    });
    _slideController.forward();
  }

  void _closeFolder() {
    setState(() {
      _contextMenuFav = null;
      _contextMenuFolder = null;
      _contextMenuAnchorGlobal = null;
      _activeFolderId = null;
    });
    _slideController.reverse();
  }

  Future<void> _handleAddFolder() async {
    if (widget.controller.isFoldersFull) {
      PlateToast.warning(
        '폴더는 최대 ${FavoriteMealController.maxFolders}개까지 만들 수 있습니다',
      );
      return;
    }
    _folderIconController.startAnimation();
    final result = await showFavoriteFolderDialog(
      context,
      title: '새 폴더',
    );
    if (!mounted || result == null) return;
    final created = await widget.controller.addFolder(
      result.name,
      color: result.color,
    );
    if (!mounted) return;
    if (created == null) {
      PlateToast.warning(
        '폴더는 최대 ${FavoriteMealController.maxFolders}개까지 만들 수 있습니다',
      );
      return;
    }
    PlateToast.success('${result.name} 폴더 추가됨');
  }

  List<FavoriteMeal> _currentSectionMeals() {
    final folderId = _activeFolderId;
    if (folderId != null) {
      return widget.controller.favoritesInFolder(folderId);
    }
    return widget.controller.rootFavorites;
  }

  double _computeListOriginY(
    List<String> orderedIds,
    Map<String, GlobalKey> keys,
    double slotStep,
    double fallbackY,
  ) {
    for (var i = 0; i < orderedIds.length; i++) {
      final box = keys[orderedIds[i]]?.currentContext?.findRenderObject()
          as RenderBox?;
      if (box != null && box.hasSize) {
        return box.localToGlobal(Offset.zero).dy - (i * slotStep);
      }
    }
    return fallbackY;
  }

  void _handleLongPressStart(
    FavoriteMeal fav,
    LongPressStartDetails details,
  ) {
    HapticFeedback.mediumImpact();
    final draggingIds =
        _isSelectionMode && _selectedIds.contains(fav.id) && _selectedIds.isNotEmpty
            ? _selectedIds.toList()
            : [fav.id];
    final sectionMeals = _currentSectionMeals();
    final itemBox =
        _itemKeys[fav.id]?.currentContext?.findRenderObject() as RenderBox?;
    final measuredHeight =
        (itemBox != null && itemBox.hasSize) ? itemBox.size.height : 72.0;
    final slotStep = math.max(1.0, measuredHeight + AppSpacing.bentoGap);
    final originY = _computeListOriginY(
      sectionMeals.map((m) => m.id).toList(),
      _itemKeys,
      slotStep,
      details.globalPosition.dy,
    );
    final draggingSet = draggingIds.toSet();
    var initialRemainingIndex = 0;
    for (final m in sectionMeals) {
      if (m.id == fav.id) break;
      if (!draggingSet.contains(m.id)) {
        initialRemainingIndex++;
      }
    }

    _dragCurrentGlobal.value = details.globalPosition;
    setState(() {
      _isLongPressHeld = true;
      _dragStartGlobal = details.globalPosition;
      _isDragging = false;
      _isHoveringFolderOut = false;
      _draggedItemHeight = measuredHeight;
      _dragListOriginY = originY;
      _hoveredFolderId = null;
      _dropTargetIndex = initialRemainingIndex;
      _longPressAnchorFav = fav;
      _longPressAnchorFolder = null;
      _draggingIds = draggingIds;
      _contextMenuFav = fav;
      _contextMenuFolder = null;
      _contextMenuAnchorGlobal = details.globalPosition;
    });
  }

  void _handleFolderLongPressStart(
    FavoriteFolder folder,
    LongPressStartDetails details,
  ) {
    HapticFeedback.mediumImpact();
    final folders = widget.controller.folders;
    final folderBox =
        _folderKeys[folder.id]?.currentContext?.findRenderObject() as RenderBox?;
    final measuredHeight =
        (folderBox != null && folderBox.hasSize) ? folderBox.size.height : 52.0;
    final slotStep = math.max(1.0, measuredHeight + AppSpacing.bentoGap);
    final originY = _computeListOriginY(
      folders.map((f) => f.id).toList(),
      _folderKeys,
      slotStep,
      details.globalPosition.dy,
    );
    final initialRemainingIndex =
        folders.indexWhere((f) => f.id == folder.id).clamp(0, folders.length);

    _dragCurrentGlobal.value = details.globalPosition;
    setState(() {
      _isLongPressHeld = true;
      _dragStartGlobal = details.globalPosition;
      _isDragging = false;
      _isHoveringFolderOut = false;
      _draggedItemHeight = measuredHeight;
      _dragListOriginY = originY;
      _hoveredFolderId = null;
      _dropTargetIndex = null;
      _folderDropTargetIndex = initialRemainingIndex;
      _longPressAnchorFav = null;
      _longPressAnchorFolder = folder;
      _draggingIds = const [];
      _contextMenuFav = null;
      _contextMenuFolder = folder;
      _contextMenuAnchorGlobal = details.globalPosition;
    });
  }

  void _handleFolderLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final start = _dragStartGlobal;
    if (start == null) return;

    final current = details.globalPosition;
    var nextDragging = _isDragging;
    if (!nextDragging && (current - start).distance >= 12.0) {
      nextDragging = true;
    }

    int? nextFolderDropIndex = _folderDropTargetIndex;
    if (nextDragging) {
      final remainingCount =
          math.max(0, widget.controller.folders.length - 1);
      final slotStep = math.max(1.0, _draggedItemHeight + AppSpacing.bentoGap);
      nextFolderDropIndex = ((current.dy - _dragListOriginY) / slotStep)
          .floor()
          .clamp(0, remainingCount);
    }

    _dragCurrentGlobal.value = current;
    final stateChanged = nextDragging != _isDragging ||
        nextFolderDropIndex != _folderDropTargetIndex ||
        _hoveredFolderId != null ||
        (nextDragging && _contextMenuFolder != null);
    if (!stateChanged) return;

    setState(() {
      _isDragging = nextDragging;
      if (nextDragging) {
        _contextMenuFolder = null;
        _contextMenuAnchorGlobal = null;
      }
      _hoveredFolderId = null; // 폴더 안에 폴더 넣기 불가
      _folderDropTargetIndex = nextFolderDropIndex;
    });
  }

  Future<void> _handleFolderLongPressEnd(LongPressEndDetails details) async {
    final wasDragging = _isDragging;
    final anchorFolder = _longPressAnchorFolder;
    final dropIndex = _folderDropTargetIndex;

    _resetDragState();

    if (!wasDragging || anchorFolder == null || dropIndex == null) {
      return;
    }

    final folders = widget.controller.folders;
    final remaining = <FavoriteFolder>[];
    for (final folder in folders) {
      if (folder.id != anchorFolder.id) {
        remaining.add(folder);
      }
    }
    final clampedInsert = dropIndex.clamp(0, remaining.length);
    remaining.insert(clampedInsert, anchorFolder);
    await widget.controller.reorderFolders(
      remaining.map((f) => f.id).toList(),
    );
  }

  String? _hitTestFolderId(Offset globalPosition) {
    if (_activeFolderId != null) return null;
    for (final entry in _folderKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final rect = topLeft & box.size;
      if (rect.contains(globalPosition)) {
        return entry.key;
      }
    }
    return null;
  }

  bool _hitTestFolderHeader(Offset globalPosition) {
    if (_activeFolderId == null) return false;
    final box =
        _folderHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.contains(globalPosition);
  }

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final start = _dragStartGlobal;
    if (start == null) return;

    final current = details.globalPosition;
    var nextDragging = _isDragging;
    if (!nextDragging && (current - start).distance >= 12.0) {
      nextDragging = true;
    }

    String? nextHoveredFolder;
    var nextHoveringFolderOut = false;
    int? nextDropIndex = _dropTargetIndex;
    if (nextDragging) {
      nextHoveringFolderOut = _hitTestFolderHeader(current);
      nextHoveredFolder =
          nextHoveringFolderOut ? null : _hitTestFolderId(current);
      if (nextHoveredFolder == null && !nextHoveringFolderOut) {
        final sectionMeals = _currentSectionMeals();
        final draggingSet = _draggingIds.toSet();
        final remainingCount = sectionMeals
            .where((e) => !draggingSet.contains(e.id))
            .length;
        final slotStep = math.max(1.0, _draggedItemHeight + AppSpacing.bentoGap);
        nextDropIndex = ((current.dy - _dragListOriginY) / slotStep)
            .floor()
            .clamp(0, remainingCount);
      }
    }

    _dragCurrentGlobal.value = current;
    final stateChanged = nextDragging != _isDragging ||
        nextHoveredFolder != _hoveredFolderId ||
        nextHoveringFolderOut != _isHoveringFolderOut ||
        nextDropIndex != _dropTargetIndex ||
        (nextDragging && _contextMenuFav != null);
    if (!stateChanged) return;

    setState(() {
      _isDragging = nextDragging;
      if (nextDragging) {
        _contextMenuFav = null;
        _contextMenuAnchorGlobal = null;
      }
      _hoveredFolderId = nextHoveredFolder;
      _isHoveringFolderOut = nextHoveringFolderOut;
      _dropTargetIndex = nextDropIndex;
    });
  }

  Future<void> _handleLongPressEnd(LongPressEndDetails details) async {
    final wasDragging = _isDragging;
    final draggingIds = List<String>.from(_draggingIds);
    final hoveredFolderId = _hoveredFolderId;
    final hoveringFolderOut = _isHoveringFolderOut;
    final dropIndex = _dropTargetIndex;

    _resetDragState();

    if (!wasDragging) return;

    if (hoveringFolderOut && draggingIds.isNotEmpty) {
      await widget.controller.moveFavoritesToFolder(
        mealIds: draggingIds,
        folderId: null,
      );
      if (!mounted) return;
      if (draggingIds.any(_selectedIds.contains)) {
        _exitSelectionMode();
      }
      PlateToast.success(
        draggingIds.length > 1
            ? '${draggingIds.length}개 항목을 폴더 밖으로 이동'
            : '폴더 밖으로 이동됨',
      );
      return;
    }

    if (hoveredFolderId != null && draggingIds.isNotEmpty) {
      await widget.controller.moveFavoritesToFolder(
        mealIds: draggingIds,
        folderId: hoveredFolderId,
      );
      final folderName = _resolveFolder(hoveredFolderId)?.name;
      if (!mounted) return;
      if (draggingIds.any(_selectedIds.contains)) {
        _exitSelectionMode();
      }
      if (folderName != null) {
        PlateToast.success(
          draggingIds.length > 1
              ? '${draggingIds.length}개 항목을 $folderName 폴더로 이동'
              : '$folderName 폴더로 이동됨',
        );
      }
      return;
    }

    if (dropIndex != null && draggingIds.isNotEmpty) {
      final sectionMeals = _currentSectionMeals();
      final draggingSet = draggingIds.toSet();
      final remaining = <FavoriteMeal>[];
      final moving = <FavoriteMeal>[];

      for (final meal in sectionMeals) {
        if (draggingSet.contains(meal.id)) {
          moving.add(meal);
        } else {
          remaining.add(meal);
        }
      }

      final clampedInsert = dropIndex.clamp(0, remaining.length);
      remaining.insertAll(clampedInsert, moving);
      await widget.controller.reorderFavorites(
        orderedIds: remaining.map((e) => e.id).toList(),
        folderId: _activeFolderId,
      );
    }
  }

  void _resetDragState() {
    _dragCurrentGlobal.value = null;
    setState(() {
      _isLongPressHeld = false;
      _isDragging = false;
      _isHoveringFolderOut = false;
      _dragStartGlobal = null;
      _draggingIds = const [];
      _longPressAnchorFav = null;
      _longPressAnchorFolder = null;
      _hoveredFolderId = null;
      _dropTargetIndex = null;
      _folderDropTargetIndex = null;
    });
  }

  Future<void> _handleFolderContextMenuAction(
    FavoriteLongPressAction action,
  ) async {
    final folder = _contextMenuFolder;
    _dismissContextMenu();
    if (folder == null) return;

    switch (action) {
      case FavoriteLongPressAction.select:
        return;
      case FavoriteLongPressAction.edit:
        final result = await showFavoriteFolderDialog(
          context,
          title: '폴더 수정',
          initialName: folder.name,
          initialColor: folder.color,
        );
        if (!mounted ||
            result == null ||
            (result.name == folder.name && result.color == folder.color)) {
          return;
        }
        await widget.controller.updateFolder(
          folder.id,
          name: result.name,
          color: result.color,
        );
        if (!mounted) return;
        PlateToast.success('폴더가 수정되었습니다');
      case FavoriteLongPressAction.delete:
        final count = widget.controller.favoritesInFolder(folder.id).length;
        final message = count > 0
            ? '${folder.name} 폴더를 삭제하면 안에 저장된 $count개의 즐겨찾기도 함께 삭제됩니다.'
            : '${folder.name} 폴더를 삭제하시겠습니까?';
        final confirmed = await showPlateConfirmDialog(
          context,
          title: '폴더 삭제',
          message: message,
          confirmLabel: '삭제',
          isDestructive: true,
        );
        if (!mounted || !confirmed) return;
        if (_activeFolderId == folder.id) {
          _closeFolder();
        }
        await widget.controller.removeFolder(folder.id);
        if (!mounted) return;
        PlateToast.show('폴더를 삭제했습니다');
    }
  }

  Future<void> _handleContextMenuAction(FavoriteLongPressAction action) async {
    final fav = _contextMenuFav;
    _dismissContextMenu();
    if (fav == null) return;

    switch (action) {
      case FavoriteLongPressAction.select:
        setState(() {
          _isSelectionMode = true;
          _selectedIds
            ..clear()
            ..add(fav.id);
        });
      case FavoriteLongPressAction.edit:
        widget.onEditFavorite(fav);
      case FavoriteLongPressAction.delete:
        final validMealIds =
            widget.controller.favorites.map((e) => e.id).toSet();
        final batchIds = _selectedIds.where(validMealIds.contains).toList();
        if (_isSelectionMode && batchIds.isNotEmpty) {
          await widget.controller.removeFavorites(batchIds);
          if (!mounted) return;
          _exitSelectionMode();
          PlateToast.show('${batchIds.length}개 즐겨찾기를 삭제했습니다');
        } else {
          await widget.controller.removeFavorite(fav.id);
          if (!mounted) return;
          PlateToast.show('즐겨찾기에서 삭제했습니다');
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: _stackKey,
      clipBehavior: Clip.none,
      children: [
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final folders = widget.controller.folders;
            final rootFavorites = widget.controller.rootFavorites;
            final folderTarget =
                _resolveFolder(_activeFolderId ?? _displayedFolderId);
            final folderItems = folderTarget != null
                ? widget.controller.favoritesInFolder(folderTarget.id)
                : const <FavoriteMeal>[];
            final folderCounts = <String, int>{};
            var validSelectedCount = 0;
            for (final fav in widget.controller.favorites) {
              final fId = fav.folderId;
              if (fId != null) {
                folderCounts[fId] = (folderCounts[fId] ?? 0) + 1;
              }
              if (_selectedIds.contains(fav.id)) {
                validSelectedCount++;
              }
            }
            final draggingIdSet = _draggingIds.toSet();

            final rootSection = RepaintBoundary(
              child: KeyedSubtree(
                key: const Key('favorite_root_section'),
                child: FavoriteRootSection(
                  folders: folders,
                  rootFavorites: rootFavorites,
                  isDraggingFolder:
                      _isDragging && _longPressAnchorFolder != null,
                  isDraggingMeal: _isDragging &&
                      _longPressAnchorFav != null &&
                      _activeFolderId == null,
                  draggingIds: draggingIdSet,
                  draggingFolderId: _longPressAnchorFolder?.id,
                  hoveredFolderId: _hoveredFolderId,
                  dropTargetIndex: _dropTargetIndex,
                  folderDropTargetIndex: _folderDropTargetIndex,
                  draggedItemHeight: _draggedItemHeight,
                  bottomPadding: 88.0,
                  buildFolderTile: (folder, radius) => FavoriteFolderTile(
                    folderKey: _keyForFolder(folder.id),
                    folder: folder,
                    itemCount: folderCounts[folder.id] ?? 0,
                    borderRadius: radius,
                    isDropHovered: _isDragging &&
                        _longPressAnchorFav != null &&
                        _hoveredFolderId == folder.id,
                    isLifted: _isLongPressHeld &&
                        !_isDragging &&
                        _longPressAnchorFolder?.id == folder.id,
                    onTap: () => _openFolder(folder),
                    onLongPressStart: (details) => _handleFolderLongPressStart(
                      folder,
                      details,
                    ),
                    onLongPressMoveUpdate: _handleFolderLongPressMoveUpdate,
                    onLongPressEnd: _handleFolderLongPressEnd,
                    onLongPressCancel: _resetDragState,
                  ),
                  buildMealTile: _buildMealTile,
                ),
              ),
            );

            final folderSection = RepaintBoundary(
              child: KeyedSubtree(
                key: const Key('favorite_folder_section'),
                child: folderTarget == null
                    ? const SizedBox.shrink()
                    : FavoriteFolderSection(
                        folderHeaderKey: _folderHeaderKey,
                        folder: folderTarget,
                        items: folderItems,
                        isDraggingMealInFolder: _isDragging &&
                            _longPressAnchorFav != null &&
                            _activeFolderId != null,
                        isHoveringFolderOut: _isHoveringFolderOut,
                        draggingIds: draggingIdSet,
                        dropTargetIndex: _dropTargetIndex,
                        draggedItemHeight: _draggedItemHeight,
                        bottomPadding: 88.0,
                        onCloseFolder: _closeFolder,
                        buildMealTile: _buildMealTile,
                      ),
              ),
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(
                  child: AnimatedBuilder(
                    animation: _slideCurve,
                    builder: (context, _) {
                      final t = _slideCurve.value;
                      return Stack(
                        children: [
                          // 1. 좌측 루트 목록 섹션
                          Positioned.fill(
                            child: IgnorePointer(
                              ignoring: t > 0.5,
                              child: FractionalTranslation(
                                translation: Offset(-t, 0),
                                child: rootSection,
                              ),
                            ),
                          ),

                          // 2. 우측 폴더 내부 목록 섹션
                          if (t > 0.0 || _activeFolderId != null)
                            Positioned.fill(
                              child: IgnorePointer(
                                ignoring: t <= 0.5,
                                child: FractionalTranslation(
                                  translation: Offset(1.0 - t, 0),
                                  child: folderSection,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),

                // 하단 페이드 마스크 + 액션 바
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned.fill(
                        child: PlateEdgeFadeMask(
                          key: const Key('favorite_bottom_fade'),
                          color: AppColors.surface,
                          colors: [
                            AppColors.surface,
                            AppColors.surface.withValues(alpha: 0.72),
                            AppColors.surface.withValues(alpha: 0.0),
                          ],
                          stops: const [0.15, 0.65, 1.0],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 28),
                        child: FavoriteBottomActionBar(
                          isSelectionMode: _isSelectionMode,
                          inFolder: _activeFolderId != null,
                          hasSelectedItems: validSelectedCount > 0,
                          folderIconController: _folderIconController,
                          onAddFolder: _handleAddFolder,
                          onAddNewFavorite: () {
                            if (widget.controller.isFavoritesFull) {
                              PlateToast.warning(
                                '즐겨찾기는 최대 ${FavoriteMealController.maxFavorites}개까지 저장할 수 있습니다',
                              );
                              return;
                            }
                            widget.onAddNewFavorite(_activeFolderId);
                          },
                          onMoveSelectedHere: _handleMoveSelectedHere,
                          onCancelSelection: _exitSelectionMode,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),

        // 꾹 누른 위치 인라인 드롭다운 메뉴
        if ((_contextMenuFav != null || _contextMenuFolder != null) &&
            !_isDragging)
          ...buildFavoriteContextMenuOverlay(
            stackKey: _stackKey,
            anchorGlobal: _contextMenuAnchorGlobal,
            isLongPressHeld: _isLongPressHeld,
            isFolderMenu: _contextMenuFolder != null,
            isBatchDelete: _contextMenuFolder == null &&
                _isSelectionMode &&
                _selectedIds.isNotEmpty,
            selectedCount: _selectedIds.length,
            onDismiss: _dismissContextMenu,
            onFolderAction: _handleFolderContextMenuAction,
            onMealAction: _handleContextMenuAction,
          ),

        // 드래그 중 손가락을 따라다니는 고스트 카드 (Positioned.fill 내부 Transform.translate로 Stack relayout 방지)
        if (_isDragging &&
            (_longPressAnchorFav != null || _longPressAnchorFolder != null))
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<Offset?>(
                valueListenable: _dragCurrentGlobal,
                builder: (context, dragOffset, _) {
                  if (dragOffset == null) return const SizedBox.shrink();
                  return FavoriteDragGhost(
                    stackKey: _stackKey,
                    dragCurrentGlobal: dragOffset,
                    settings: widget.settings,
                    folderAnchor: _longPressAnchorFolder,
                    folderItemCount: _longPressAnchorFolder != null
                        ? widget.controller
                            .favoritesInFolder(_longPressAnchorFolder!.id)
                            .length
                        : 0,
                    mealAnchor: _longPressAnchorFav,
                    draggingCount: _draggingIds.length,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMealTile(FavoriteMeal fav, BorderRadius borderRadius) {
    final isSelected = _selectedIds.contains(fav.id);
    final isLifted =
        _isLongPressHeld && !_isDragging && _draggingIds.contains(fav.id);

    return FavoriteMealTile(
      itemKey: _keyForItem(fav.id),
      fav: fav,
      settings: widget.settings,
      borderRadius: borderRadius,
      isSelectionMode: _isSelectionMode,
      isSelected: isSelected,
      isLifted: isLifted,
      isDraggingAny: _isDragging,
      isSubmitting: _isSubmitting,
      onDismissDelete: () async {
        try {
          await widget.controller.removeFavorite(fav.id);
          PlateToast.show('즐겨찾기에서 삭제했습니다');
        } catch (e) {
          AppLogger.error('즐겨찾기 삭제 오류: $e');
          PlateToast.error('즐겨찾기를 삭제하지 못했습니다');
        }
      },
      onTap: () => _handleSelect(fav),
      onLongPressStart: (details) => _handleLongPressStart(fav, details),
      onLongPressMoveUpdate: _handleLongPressMoveUpdate,
      onLongPressEnd: _handleLongPressEnd,
      onLongPressCancel: _resetDragState,
    );
  }
}
