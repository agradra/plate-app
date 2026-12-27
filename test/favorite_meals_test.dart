import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/app.dart';
import 'package:plate_app/components/common/icons/folder_plus_corner_icon.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/common/sliding_number.dart';
import 'package:plate_app/components/diet/favorite_meals_popup.dart';
import 'package:plate_app/components/diet/favorites/favorite_tiles.dart';
import 'package:plate_app/components/diet/meal_entry_card.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/favorite_folder.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/state/favorite_meal_controller.dart';
import 'package:plate_app/theme/app_colors.dart';

Finder _findFavoriteItemByPrefix() {
  return find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('favorite_item_');
  });
}

Finder _findFavoriteDeleteByPrefix() {
  return find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('favorite_delete_');
  });
}

Finder _findFavoriteFolderByPrefix() {
  return find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> &&
        key.value.startsWith('favorite_folder_folder_');
  });
}

void main() {
  testWidgets('직접 입력 팝업에는 즐겨찾기 저장 토글이 없고, 즐겨찾기에서 등록한 항목을 탭하면 오늘 식단에 추가된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 1. 직접 입력 팝업에 즐겨찾기 저장 토글이 없는지 확인
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_meal')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('meal_save_favorite_toggle')), findsNothing);
    expect(find.text('즐겨찾기에도 저장'), findsNothing);

    await tester.tap(find.byKey(const Key('plate_popup_close')));
    await tester.pumpAndSettle();

    // 2. 즐겨찾기 팝업에서 새 즐겨찾기 등록
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('meal_name_input')), '닭가슴살 샐러드');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '20');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '35');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '10');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.text('즐겨찾기에 추가했습니다'), findsOneWidget);

    // 3. 아래에 유지된 즐겨찾기 팝업에서 저장된 항목 탭 -> 오늘 식단에 추가 (20*4 + 35*4 + 10*9 = 310 kcal)
    expect(find.byType(FavoriteMealsPopup), findsOneWidget);
    expect(_findFavoriteItemByPrefix(), findsOneWidget);
    // 공용 MealBlockCard를 사용하고 X 삭제 버튼 대신 스와이프 삭제(Dismissible)를 지원
    expect(
      find.descendant(
        of: find.byType(FavoriteMealsPopup),
        matching: find.byType(MealBlockCard),
      ),
      findsOneWidget,
    );
    expect(_findFavoriteDeleteByPrefix(), findsNothing);
    expect(
      find.descendant(
        of: find.byType(FavoriteMealsPopup),
        matching: find.byType(Dismissible),
      ),
      findsOneWidget,
    );

    await tester.tap(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SlidingNumber>(
            find.byKey(const Key('diet_progress_calorie_value')),
          )
          .value,
      310,
    );
    expect(find.text('닭가슴살 샐러드 추가됨'), findsOneWidget);
  });

  testWidgets('즐겨찾기 팝업에서 새 즐겨찾기를 추가하고 삭제할 수 있다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 1. 빈 즐겨찾기 팝업 열기
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_empty_state')), findsOneWidget);
    expect(find.text('저장된 즐겨찾기가 없습니다'), findsOneWidget);

    // 새 즐겨찾기 추가 버튼 왼쪽에 폴더 추가 버튼 + FolderPlusCornerIcon 배치 확인
    final folderBtnFinder = find.byKey(const Key('favorite_add_folder_btn'));
    final addNewBtnFinder = find.byKey(const Key('favorite_add_new_btn'));
    expect(folderBtnFinder, findsOneWidget);
    expect(
      find.descendant(
        of: folderBtnFinder,
        matching: find.byType(FolderPlusCornerIcon),
      ),
      findsOneWidget,
    );
    expect(
      tester.getRect(folderBtnFinder).right,
      lessThanOrEqualTo(tester.getRect(addNewBtnFinder).left),
    );

    // 2. 새 즐겨찾기 추가
    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('meal_name_input')), '프로틴 쉐이크');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '5');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '25');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '2');

    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.text('즐겨찾기에 추가했습니다'), findsOneWidget);
    expect(find.byKey(const Key('diet_empty_state')), findsOneWidget);

    // 3. 아래에 유지된 즐겨찾기 팝업에서 항목 확인 및 삭제
    expect(find.text('프로틴 쉐이크'), findsOneWidget);
    expect(_findFavoriteDeleteByPrefix(), findsNothing);

    // 오른쪽 스와이프로 즐겨찾기 삭제
    await tester.drag(
      _findFavoriteItemByPrefix().first,
      const Offset(250, 0),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_empty_state')), findsOneWidget);
    expect(find.text('즐겨찾기에서 삭제했습니다'), findsOneWidget);
  });

  testWidgets('폴더 추가 다이얼로그로 폴더를 만들고 탭 시 리스트가 좌측으로 이동하며 폴더 내 즐겨찾기가 표시된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 1. 즐겨찾기 팝업 열기 -> 폴더 추가 버튼 탭 -> 입력 다이얼로그 표시
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plate_input_dialog_field')), findsOneWidget);
    expect(find.byKey(const Key('plate_input_dialog_confirm')), findsOneWidget);

    // 2. 폴더 이름 입력 후 체크 버튼 탭 -> 폴더 생성 확인
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '아침 루틴',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    expect(find.text('아침 루틴'), findsOneWidget);
    expect(find.text('0개'), findsOneWidget);
    expect(_findFavoriteFolderByPrefix(), findsOneWidget);

    // 3. 폴더 탭 -> 루트 섹션이 좌측으로 이동하고 우측에서 폴더 섹션이 들어옴
    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();

    final rootRect =
        tester.getRect(find.byKey(const Key('favorite_root_section')));
    final folderRect =
        tester.getRect(find.byKey(const Key('favorite_folder_section')));
    expect(rootRect.right, lessThanOrEqualTo(1.0));
    expect(folderRect.left, closeTo(0.0, 1.0));
    expect(find.byKey(const Key('favorite_folder_empty_state')), findsOneWidget);

    // 4. 폴더 내부에서 새 즐겨찾기 추가 -> 해당 폴더 안에 저장됨
    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('meal_name_input')), '그릭요거트');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '12');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '15');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '4');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 추가 팝업이 닫히며 바로 폴더 화면으로 복귀하고, 그릭요거트가 폴더 내에 표시됨
    expect(find.text('그릭요거트'), findsOneWidget);
    await tester.tap(find.byKey(const Key('favorite_folder_back_btn')));
    await tester.pumpAndSettle();
    expect(find.text('1개'), findsOneWidget);
    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();
    expect(find.text('그릭요거트'), findsOneWidget);

    // 뒤로가기 버튼으로 루트 복귀
    await tester.tap(find.byKey(const Key('favorite_folder_back_btn')));
    await tester.pumpAndSettle();
    final rootAfterBack =
        tester.getRect(find.byKey(const Key('favorite_root_section')));
    expect(rootAfterBack.left, closeTo(0.0, 1.0));

    // 다시 폴더 진입 후 시스템 이전 버튼(handlePopRoute) -> 팝업이 닫히지 않고 우측으로 돌아가며 루트 복귀
    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();
    expect(find.text('그릭요거트'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plate_popup_sheet')), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('favorite_root_section'))).left,
      closeTo(0.0, 1.0),
    );

    // 루트 상태에서 시스템 이전 버튼 -> 팝업 전체 닫힘
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plate_popup_sheet')), findsNothing);
  });

  testWidgets('즐겨찾기 항목을 꾹 누르면 선택·수정·삭제 메뉴가 뜨고 수정·삭제가 동작한다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 즐겨찾기 1건 등록
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '오트밀');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '30');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '10');
    await tester.enterText(find.byKey(const Key('meal_nutrient_fat')), '5');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 아래에 유지된 즐겨찾기 팝업에서 꾹 누르기 -> 선택/수정/삭제 확인
    // 손을 떼지 않고 꾹 누르고만 있어도 즉시 인라인 드롭다운이 뜸
    final holdGesture = await tester.startGesture(
      tester.getCenter(_findFavoriteItemByPrefix().first),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_context_menu')), findsOneWidget);
    expect(find.byKey(const Key('favorite_action_select')), findsOneWidget);
    expect(find.byKey(const Key('favorite_action_edit')), findsOneWidget);
    expect(find.byKey(const Key('favorite_action_delete')), findsOneWidget);

    // 손을 떼도 드롭다운이 유지되고 다시 0부터 깜빡이지 않음
    await holdGesture.up();
    await tester.pump();
    final menuOpacity = tester.widget<Opacity>(
      find.ancestor(
        of: find.byKey(const Key('favorite_context_menu')),
        matching: find.byType(Opacity),
      ),
    );
    expect(menuOpacity.opacity, 1.0);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('favorite_context_menu')), findsOneWidget);

    // 수정 -> 이름 및 탄수화물 변경
    await tester.tap(find.byKey(const Key('favorite_action_edit')));
    await tester.pumpAndSettle();

    expect(find.text('즐겨찾기 수정'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('meal_name_input')), '바나나 오트밀');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '40');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.text('바나나 오트밀 수정됨'), findsOneWidget);

    // 수정 완료 후 별도 재오픈 없이 바로 즐겨찾기 팝업으로 복귀함
    expect(find.byType(FavoriteMealsPopup), findsOneWidget);
    expect(find.text('바나나 오트밀'), findsOneWidget);
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_delete')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_empty_state')), findsOneWidget);
  });

  testWidgets('선택 모드에서 체크박스로 여러 개 선택 후 꾹 누르면 일괄 삭제된다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    Future<void> addFav(String name) async {
      await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('meal_name_input')), name);
      await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '10');
      await tester.tap(find.byKey(const Key('meal_submit_btn')));
      await tester.pumpAndSettle();
    }

    await addFav('항목 A');
    await addFav('항목 B');

    expect(_findFavoriteItemByPrefix(), findsNWidgets(2));

    // 첫 번째 항목 꾹 누르기 -> 선택
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_select')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_selection_bar')), findsNothing);
    expect(find.byKey(const Key('favorite_move_here_btn')), findsOneWidget);
    expect(find.byKey(const Key('favorite_selection_cancel_btn')), findsOneWidget);
    expect(find.text('여기로 이동'), findsOneWidget);
    expect(find.text('취소'), findsOneWidget);

    // 선택된 첫 번째 카드에 primary 테두리가 적용되는지 확인
    final selectedContainer = tester.widget<AnimatedContainer>(
      find
          .descendant(
            of: _findFavoriteItemByPrefix().first,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final fg = selectedContainer.foregroundDecoration as BoxDecoration?;
    expect(fg?.border?.top.color, AppColors.primary);

    // 두 번째 항목 탭해 추가 선택 (총 2개 선택)
    await tester.tap(_findFavoriteItemByPrefix().at(1));
    await tester.pumpAndSettle();

    // 선택된 상태에서 다시 꾹 누르기 -> 인라인 삭제 메뉴 확인 후 탭해 2개 일괄 삭제
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_context_menu')), findsOneWidget);
    expect(find.text('2개 삭제'), findsOneWidget);
    await tester.tap(find.byKey(const Key('favorite_action_delete')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_empty_state')), findsOneWidget);
    expect(find.text('2개 즐겨찾기를 삭제했습니다'), findsOneWidget);
  });

  testWidgets('꾹 누른 채 드래그해 순서를 변경하거나 폴더 위로 이동해 넣을 수 있다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    Future<void> addFav(String name) async {
      await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('meal_name_input')), name);
      await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '10');
      await tester.tap(find.byKey(const Key('meal_submit_btn')));
      await tester.pumpAndSettle();
    }

    await addFav('첫째');
    await addFav('둘째');

    // 폴더 생성
    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '점심 폴더',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    // 1. 순서 변경: 위에 있는 '둘째'를 '첫째' 아래로 꾹 누른 채 드래그
    final secondBefore = tester.getRect(find.text('둘째'));
    final firstBefore = tester.getRect(find.text('첫째'));
    expect(secondBefore.top, lessThan(firstBefore.top));

    final dragStart = tester.getCenter(find.text('둘째'));
    final reorderTarget =
        Offset(firstBefore.center.dx, firstBefore.bottom + 8);
    final gesture1 = await tester.startGesture(dragStart);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pump();
    // 가만히 있을 때는 드롭다운 메뉴가 보이다가, 움직이면 즉시 사라지고 고스트가 나타남
    expect(find.byKey(const Key('favorite_context_menu')), findsOneWidget);
    await gesture1.moveTo(reorderTarget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('favorite_context_menu')), findsNothing);
    expect(find.byKey(const Key('favorite_drag_ghost')), findsOneWidget);
    // 드래그 중에도 원래 크기만큼의 빈 공간이 유지되고 뒤쪽 블럭('첫째')이 실시간으로 위로 피해서 이동함
    expect(find.byKey(const Key('favorite_drag_placeholder')), findsOneWidget);
    final firstDuringDrag = tester.getRect(find.text('첫째'));
    expect(firstDuringDrag.top, lessThan(firstBefore.top));
    await gesture1.up();
    await tester.pumpAndSettle();

    final secondAfter = tester.getRect(find.text('둘째'));
    final firstAfter = tester.getRect(find.text('첫째'));
    expect(firstAfter.top, lessThan(secondAfter.top));

    // 2. 폴더로 이동: '첫째'를 '점심 폴더' 위로 꾹 누른 채 드래그
    final firstCenter = tester.getCenter(find.text('첫째'));
    final folderCenter = tester.getCenter(find.text('점심 폴더'));
    final gesture2 = await tester.startGesture(firstCenter);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture2.moveTo(folderCenter);
    await tester.pump();
    await gesture2.up();
    await tester.pumpAndSettle();

    expect(find.text('1개'), findsOneWidget);
    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();
    expect(find.text('첫째'), findsOneWidget);
  });

  testWidgets('폴더 꾹 누르기로 이름 수정·위치 이동(중첩 불가)·경고 후 삭제가 동작한다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    Future<void> createFolder(String name) async {
      await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('plate_input_dialog_field')),
        name,
      );
      await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await createFolder('폴더 A');
    await createFolder('폴더 B'); // 최신이 위 -> 폴더 B, 폴더 A

    // 폴더 B 안에 즐겨찾기 1건 추가
    await tester.tap(find.text('폴더 B'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '내부 식단');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '10');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 폴더 화면이 유지된 상태에서 뒤로가기 후 루트에서 1. 폴더 B 꾹 누르기
    await tester.tap(find.byKey(const Key('favorite_folder_back_btn')));
    await tester.pumpAndSettle();

    // 1. 폴더 B 꾹 누르기 -> 인라인 드롭다운에서 수정
    final holdB = await tester.startGesture(tester.getCenter(find.text('폴더 B')));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('favorite_folder_action_edit')), findsOneWidget);
    expect(
      find.byKey(const Key('favorite_folder_action_delete')),
      findsOneWidget,
    );
    await holdB.up();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_folder_action_edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '변경된 폴더',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('변경된 폴더'), findsOneWidget);

    // 2. 폴더 위치 이동: 위에 있는 '변경된 폴더'를 '폴더 A' 아래로 드래그 (중첩 없이 위치만 변경)
    final editedBefore = tester.getRect(find.text('변경된 폴더'));
    final folderABefore = tester.getRect(find.text('폴더 A'));
    expect(editedBefore.top, lessThan(folderABefore.top));

    final dragFolder =
        await tester.startGesture(tester.getCenter(find.text('변경된 폴더')));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await dragFolder.moveTo(
      Offset(folderABefore.center.dx, folderABefore.bottom + 8),
    );
    await tester.pump();
    expect(find.byKey(const Key('favorite_context_menu')), findsNothing);
    expect(find.byKey(const Key('favorite_drag_ghost')), findsOneWidget);
    await dragFolder.up();
    await tester.pumpAndSettle();

    expect(_findFavoriteFolderByPrefix(), findsNWidgets(2));
    expect(
      tester.getRect(find.text('폴더 A')).top,
      lessThan(tester.getRect(find.text('변경된 폴더')).top),
    );

    // 3. '변경된 폴더' 꾹 누르기 -> 삭제 -> 경고 다이얼로그 확인 -> 폴더와 내부 식단 모두 삭제
    await tester.longPress(find.text('변경된 폴더'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_folder_action_delete')));
    await tester.pumpAndSettle();

    expect(find.textContaining('함께 삭제됩니다'), findsOneWidget);
    await tester.tap(find.byKey(const Key('plate_confirm_dialog_confirm')));
    await tester.pumpAndSettle();

    expect(find.text('변경된 폴더'), findsNothing);
    expect(find.text('내부 식단'), findsNothing);
    expect(_findFavoriteFolderByPrefix(), findsOneWidget);
  });

  testWidgets('폴더 내에서 식단 블럭을 꾹 눌러 상단 폴더 이름 영역으로 이동하면 폴더 바깥으로 꺼내진다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 즐겨찾기 열기 -> 폴더 생성 -> 폴더 진입 -> 식단 1건 추가
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '간식 폴더',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('간식 폴더'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '아몬드');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '5');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 추가 팝업이 닫히며 바로 '간식 폴더' 화면으로 복귀됨
    expect(find.text('아몬드'), findsOneWidget);

    // '아몬드'를 꾹 누른 채 상단 폴더 이름 영역(favorite_folder_back_btn) 위로 드래그
    final itemCenter = tester.getCenter(find.text('아몬드'));
    final headerCenter =
        tester.getCenter(find.byKey(const Key('favorite_folder_back_btn')));
    final dragOut = await tester.startGesture(itemCenter);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await dragOut.moveTo(headerCenter);
    await tester.pump();

    expect(find.text('바깥으로 이동'), findsOneWidget);
    await dragOut.up();
    await tester.pumpAndSettle();

    expect(find.text('폴더 밖으로 이동됨'), findsOneWidget);
    expect(find.byKey(const Key('favorite_folder_empty_state')), findsOneWidget);

    // 루트로 복귀 시 폴더 카운트는 0개이고 '아몬드'가 루트에 표시됨
    await tester.tap(find.byKey(const Key('favorite_folder_back_btn')));
    await tester.pumpAndSettle();
    expect(find.text('0개'), findsOneWidget);
    expect(find.text('아몬드'), findsOneWidget);
  });

  test('즐겨찾기는 최대 100개, 폴더는 최대 50개까지만 저장할 수 있다', () async {
    final controller = FavoriteMealController();

    for (var i = 0; i < FavoriteMealController.maxFavorites; i++) {
      final created = await controller.addFavorite(
        name: '식단 $i',
        nutrition: const MealNutrition(calories: 100),
      );
      expect(created, isNotNull);
    }
    expect(controller.favorites.length, FavoriteMealController.maxFavorites);
    expect(controller.isFavoritesFull, isTrue);

    final overflowFavorite = await controller.addFavorite(
      name: '초과 식단',
      nutrition: const MealNutrition(calories: 100),
    );
    expect(overflowFavorite, isNull);
    expect(controller.favorites.length, FavoriteMealController.maxFavorites);

    for (var i = 0; i < FavoriteMealController.maxFolders; i++) {
      final created = await controller.addFolder('폴더 $i');
      expect(created, isNotNull);
    }
    expect(controller.folders.length, FavoriteMealController.maxFolders);
    expect(controller.isFoldersFull, isTrue);

    final overflowFolder = await controller.addFolder('초과 폴더');
    expect(overflowFolder, isNull);
    expect(controller.folders.length, FavoriteMealController.maxFolders);
  });

  testWidgets('즐겨찾기 100개 또는 폴더 50개 도달 시 UI 버튼 탭하면 경고 토스트를 띄우고 차단한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    final controller = FavoriteMealController();
    for (var i = 0; i < FavoriteMealController.maxFavorites; i++) {
      await controller.addFavorite(
        name: '식단 $i',
        nutrition: const MealNutrition(calories: 100),
      );
    }
    for (var i = 0; i < FavoriteMealController.maxFolders; i++) {
      await controller.addFolder('폴더 $i');
    }

    var addNewCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
        home: Scaffold(
          body: FavoriteMealsPopup(
            controller: controller,
            settings: DietSettings(),
            onSelectFavorite: (_) async {},
            onAddNewFavorite: (_) => addNewCalled = true,
            onEditFavorite: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('폴더는 최대 50개까지 만들 수 있습니다'), findsOneWidget);
    expect(find.text('새 폴더'), findsNothing);

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('즐겨찾기는 최대 100개까지 저장할 수 있습니다'), findsOneWidget);
    expect(addNewCalled, isFalse);
  });

  testWidgets('즐겨찾기 수정 팝업을 닫거나 뒤로가기하면 이전 즐겨찾기 팝업(폴더 포함)으로 돌아온다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 1. 루트에 즐겨찾기 1건 등록
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '닭가슴살');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '25');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 2. 유지된 즐겨찾기 -> 수정 열기 -> X 버튼 닫기 -> 즐겨찾기 복귀
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_edit')));
    await tester.pumpAndSettle();
    expect(find.text('즐겨찾기 수정'), findsOneWidget);

    await tester.tap(find.byKey(const Key('plate_popup_close')).last);
    await tester.pumpAndSettle();
    expect(find.byType(FavoriteMealsPopup), findsOneWidget);
    expect(find.text('닭가슴살'), findsOneWidget);

    // 3. 다시 수정 열기 -> 시스템 뒤로가기 -> 즐겨찾기 복귀
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_edit')));
    await tester.pumpAndSettle();
    expect(find.text('즐겨찾기 수정'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(FavoriteMealsPopup), findsOneWidget);

    // 4. 폴더 생성 및 진입 후 폴더 내 즐겨찾기 추가 -> 수정 -> 저장 시 해당 폴더 화면으로 복귀
    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '점심',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '현미밥');
    await tester.enterText(find.byKey(const Key('meal_nutrient_carbs')), '45');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    // 추가 팝업이 닫히며 바로 점심 폴더 화면이 유지됨 -> 현미밥 수정 -> 저장 -> 바로 점심 폴더 화면으로 복귀
    await tester.longPress(find.text('현미밥'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_edit')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('meal_name_input')), '잡곡밥');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.byType(FavoriteMealsPopup), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('favorite_folder_section'))).left,
      closeTo(0.0, 1.0),
    );
    expect(find.text('잡곡밥'), findsOneWidget);
  });

  testWidgets('선택 모드에서 폴더로 이동 후 여기로 이동 버튼으로 이동하고 취소 버튼으로 복귀한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    final controller = FavoriteMealController();
    final folder = await controller.addFolder('아침');
    expect(folder, isNotNull);
    await controller.addFavorite(
      name: '사과',
      nutrition: const MealNutrition(calories: 80),
    );

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
        home: Scaffold(
          body: FavoriteMealsPopup(
            controller: controller,
            settings: DietSettings(),
            onSelectFavorite: (_) async {},
            onAddNewFavorite: (_) {},
            onEditFavorite: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 선택 모드 진입 -> 하단 버튼이 '여기로 이동'과 '취소'로 이등분
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_select')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_move_here_btn')), findsOneWidget);
    expect(find.byKey(const Key('favorite_selection_cancel_btn')), findsOneWidget);

    // 취소 버튼 탭 -> 선택 모드 해제, '새 즐겨찾기 추가' 및 폴더 추가 버튼 복원
    await tester.tap(find.byKey(const Key('favorite_selection_cancel_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('favorite_add_new_btn')), findsOneWidget);
    expect(find.byKey(const Key('favorite_add_folder_btn')), findsOneWidget);

    // 다시 선택 모드 진입 -> '아침' 폴더 진입 -> '여기로 이동' 탭
    await tester.longPress(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_action_select')));
    await tester.pumpAndSettle();

    await tester.tap(_findFavoriteFolderByPrefix().first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorite_move_here_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('favorite_move_here_btn')));
    await tester.pumpAndSettle();

    expect(controller.favoritesInFolder(folder!.id).length, 1);
    expect(find.text('사과'), findsOneWidget);
    expect(find.byKey(const Key('favorite_add_new_btn')), findsOneWidget);
  });

  test('FavoriteMealController는 추가·이동 시 sortOrder를 순차 유지하고 reorderFolders에서 누락된 폴더를 보존한다',
      () async {
    final controller = FavoriteMealController();
    final folderA = await controller.addFolder('A');
    final folderB = await controller.addFolder('B');
    expect(folderA, isNotNull);
    expect(folderB, isNotNull);

    // 최신 폴더 B가 0, A가 1
    expect(controller.folders.map((f) => f.sortOrder).toList(), [0, 1]);

    // 일부만 전달해도 누락 폴더가 사라지지 않음
    await controller.reorderFolders([folderA!.id]);
    expect(controller.folders.map((f) => f.id).toList(), [folderA.id, folderB!.id]);

    final m1 = await controller.addFavorite(
      name: '첫째',
      nutrition: const MealNutrition(calories: 100),
    );
    final m2 = await controller.addFavorite(
      name: '둘째',
      nutrition: const MealNutrition(calories: 100),
    );
    expect(m1, isNotNull);
    expect(m2, isNotNull);
    expect(
      controller.rootFavorites.map((m) => m.sortOrder).toList(),
      [0, 1],
    );

    await controller.moveFavoritesToFolder(
      mealIds: [m1!.id],
      folderId: folderA.id,
    );
    expect(controller.favoritesInFolder(folderA.id).first.sortOrder, 0);
  });

  testWidgets('마지막 항목 드래그 시 하단 플레이스홀더가 표시되고 폴더 이름 수정 시 활성 헤더가 즉시 갱신된다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    final controller = FavoriteMealController();
    final folder = await controller.addFolder('기존 폴더');
    await controller.addFavorite(
      name: '첫번째',
      nutrition: const MealNutrition(calories: 100),
    );
    await controller.addFavorite(
      name: '마지막',
      nutrition: const MealNutrition(calories: 100),
    );

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
        home: Scaffold(
          body: FavoriteMealsPopup(
            controller: controller,
            settings: DietSettings(),
            onSelectFavorite: (_) async {},
            onAddNewFavorite: (_) {},
            onEditFavorite: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 마지막 항목(index 1)을 꾹 눌러 위로 드래그 -> 빈 슬롯 플레이스홀더가 표시됨
    final lastMealRect = tester.getRect(find.text('첫번째'));
    final firstMealRect = tester.getRect(find.text('마지막'));
    final drag = await tester.startGesture(lastMealRect.center);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await drag.moveTo(Offset(firstMealRect.center.dx, firstMealRect.top + 4));
    await tester.pump();
    expect(find.byKey(const Key('favorite_drag_placeholder')), findsOneWidget);
    await drag.up();
    await tester.pumpAndSettle();

    // 폴더 진입 후 외부 이름 변경 -> 폴더 헤더 이름이 실시간으로 갱신됨
    await tester.tap(find.text('기존 폴더'));
    await tester.pumpAndSettle();
    await controller.updateFolder(
      folder!.id,
      name: '새 폴더명',
      color: folder.color,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('favorite_folder_back_btn')),
        matching: find.text('새 폴더명'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('즐겨찾기 폴더 생성 및 수정에서 8가지 색상을 선택해 적용할 수 있다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    // 1. 기본 색상(하양)으로 폴더 생성
    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '기본 폴더',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    final defaultTileIcon = tester.widget<Icon>(
      find.descendant(
        of: find.ancestor(
          of: find.text('기본 폴더'),
          matching: find.byType(FavoriteFolderTile),
        ),
        matching: find.byIcon(Icons.folder_rounded),
      ),
    );
    expect(defaultTileIcon.color, FavoriteFolderColor.white.color);

    // 2. 핑크 색상으로 폴더 생성 -> 타일 및 폴더 헤더 아이콘에 반영됨
    await tester.tap(find.byKey(const Key('favorite_add_folder_btn')));
    await tester.pumpAndSettle();
    for (final option in FavoriteFolderColor.values) {
      expect(find.byKey(Key('folder_color_${option.key}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('folder_color_pink')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('plate_input_dialog_field')),
      '간식 폴더',
    );
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    final pinkTileIcon = tester.widget<Icon>(
      find.descendant(
        of: find.ancestor(
          of: find.text('간식 폴더'),
          matching: find.byType(FavoriteFolderTile),
        ),
        matching: find.byIcon(Icons.folder_rounded),
      ),
    );
    expect(pinkTileIcon.color, FavoriteFolderColor.pink.color);

    await tester.tap(find.text('간식 폴더'));
    await tester.pumpAndSettle();
    final pinkHeaderIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('favorite_folder_back_btn')),
        matching: find.byIcon(Icons.folder_rounded),
      ),
    );
    expect(pinkHeaderIcon.color, FavoriteFolderColor.pink.color);

    await tester.tap(find.byKey(const Key('favorite_folder_back_btn')));
    await tester.pumpAndSettle();

    // 3. 폴더 수정에서 색상만 파랑으로 변경
    await tester.longPress(find.text('간식 폴더'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('favorite_folder_action_edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('folder_color_blue')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('plate_input_dialog_confirm')));
    await tester.pumpAndSettle();

    final blueTileIcon = tester.widget<Icon>(
      find.descendant(
        of: find.ancestor(
          of: find.text('간식 폴더'),
          matching: find.byType(FavoriteFolderTile),
        ),
        matching: find.byIcon(Icons.folder_rounded),
      ),
    );
    expect(blueTileIcon.color, FavoriteFolderColor.blue.color);
  });

  test('메모를 제외한 이름·영양소가 모두 동일한 즐겨찾기는 중복 추가 및 수정이 차단된다', () async {
    final controller = FavoriteMealController();
    final folder = await controller.addFolder('아침');

    const baseNutrition = MealNutrition(
      calories: 320,
      carbs: 30,
      sugar: 2,
      protein: 25,
      fat: 10,
      saturatedFat: 3,
      transFat: 0,
      sodium: 450,
      cholesterol: 60,
    );

    final first = await controller.addFavorite(
      name: '닭가슴살 샐러드',
      nutrition: baseNutrition,
      memo: '첫 메모',
    );
    expect(first, isNotNull);

    // 메모·폴더·앞뒤 공백만 달라도 중복으로 차단
    final dup = await controller.addFavorite(
      name: '  닭가슴살 샐러드  ',
      nutrition: baseNutrition,
      memo: '다른 메모',
      folderId: folder!.id,
    );
    expect(dup, isNull);
    expect(controller.favorites.length, 1);

    // 영양소 하나라도 다르면 추가 허용
    final second = await controller.addFavorite(
      name: '닭가슴살 샐러드',
      nutrition: const MealNutrition(
        calories: 320,
        carbs: 30,
        sugar: 2,
        protein: 26,
        fat: 10,
        saturatedFat: 3,
        transFat: 0,
        sodium: 450,
        cholesterol: 60,
      ),
      memo: '단백질 1g 차이',
    );
    expect(second, isNotNull);
    expect(controller.favorites.length, 2);

    // 본인 항목의 메모만 수정하는 것은 허용
    final memoUpdated = await controller.updateFavorite(
      id: first!.id,
      name: '닭가슴살 샐러드',
      nutrition: baseNutrition,
      memo: '수정된 메모',
    );
    expect(memoUpdated, isNotNull);
    expect(memoUpdated!.memo, '수정된 메모');

    // 다른 항목과 동일하게 수정하는 것은 차단
    final dupUpdate = await controller.updateFavorite(
      id: second!.id,
      name: '닭가슴살 샐러드',
      nutrition: baseNutrition,
      memo: '여전히 다른 메모',
    );
    expect(dupUpdate, isNull);
    expect(
      controller.favorites.firstWhere((e) => e.id == second.id).protein,
      26,
    );
  });

  testWidgets('즐겨찾기 추가 팝업과 식단 카드에서 메모만 다른 동일 음식 저장 시 토스트로 알리고 차단한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(const PlateApp());
    await tester.pumpAndSettle();

    // 1. 즐겨찾기에 닭가슴살(단백질 25g, 메모: 메모1) 등록
    await tester.tap(find.byKey(const Key('gooey_menu_trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gooey_action_bookmark')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '닭가슴살');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '25');
    await tester.enterText(find.byKey(const Key('meal_memo_input')), '메모1');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pumpAndSettle();
    expect(find.text('즐겨찾기에 추가했습니다'), findsOneWidget);

    // 2. 메모만 바꿔 동일 음식 다시 추가 시도 -> 토스트 경고 + 팝업 유지 + 미저장
    await tester.tap(find.byKey(const Key('favorite_add_new_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal_name_input')), '닭가슴살');
    await tester.enterText(find.byKey(const Key('meal_nutrient_protein')), '25');
    await tester.enterText(find.byKey(const Key('meal_memo_input')), '메모2');
    await tester.tap(find.byKey(const Key('meal_submit_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('이미 동일한 음식이 즐겨찾기에 있습니다'), findsOneWidget);
    expect(find.text('즐겨찾기 추가'), findsOneWidget);

    // 팝업 닫고 즐겨찾기가 여전히 1건인지 확인
    await tester.tap(find.byKey(const Key('plate_popup_close')).last);
    await tester.pumpAndSettle();
    expect(_findFavoriteItemByPrefix(), findsOneWidget);

    // 3. 즐겨찾기 탭으로 오늘 식단에 추가(팝업 자동 닫힘) -> 식단 카드 액션 팝업에서 '즐겨찾기 추가' 시도
    PlateToast.reset();
    await tester.tap(_findFavoriteItemByPrefix().first);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AnimatedMealEntryCard).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meal_action_favorite')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('이미 동일한 음식이 즐겨찾기에 있습니다'), findsOneWidget);
  });

  testWidgets('즐겨찾기 타일 스와이프 시 공용 안쪽 border, 점진적 투명화, 임계점 햅틱이 동일하게 동작한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    final hapticCalls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        hapticCalls.add('${call.arguments}');
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final controller = FavoriteMealController();
    final fav = await controller.addFavorite(
      name: '단백질 쉐이크',
      nutrition: const MealNutrition(calories: 200, protein: 30),
    );
    expect(fav, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
        home: Scaffold(
          body: FavoriteMealsPopup(
            controller: controller,
            settings: DietSettings(),
            onSelectFavorite: (_) async {},
            onAddNewFavorite: (_) {},
            onEditFavorite: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final backingFinder = find.byKey(Key('favorite_swipe_backing_${fav!.id}'));
    final opacityFinder = find.byKey(Key('favorite_swipe_opacity_${fav.id}'));
    final cardRect = tester.getRect(find.text('단백질 쉐이크'));

    expect(
      (tester.widget<DecoratedBox>(backingFinder).decoration as BoxDecoration)
          .border,
      isNull,
    );
    expect(tester.widget<Opacity>(opacityFinder).opacity, 1.0);
    expect(hapticCalls, isEmpty);

    final gesture = await tester.startGesture(cardRect.center);
    // 터치 슬롭을 먼저 넘겨 스와이프를 시작한 뒤 이동 측정
    await gesture.moveBy(const Offset(-24, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();

    final draggingBorder = (tester
            .widget<DecoratedBox>(backingFinder)
            .decoration as BoxDecoration)
        .border! as Border;
    expect(draggingBorder.top.strokeAlign, BorderSide.strokeAlignInside);
    final smallOpacity = tester.widget<Opacity>(opacityFinder).opacity;
    expect(smallOpacity, lessThan(1.0));
    expect(smallOpacity, greaterThan(0.0));
    expect(hapticCalls, isEmpty);

    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    expect(tester.widget<Opacity>(opacityFinder).opacity, lessThan(smallOpacity));
    expect(hapticCalls.length, 1);

    await gesture.cancel();
    await tester.pumpAndSettle();
  });
}
