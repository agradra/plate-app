import 'package:material_ui/material_ui.dart';

import '../../../models/favorite_folder.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../common/plate_input_dialog.dart';

/// 즐겨찾기 폴더 이름과 색상을 함께 입력·수정하는 다이얼로그
Future<({String name, FavoriteFolderColor color})?> showFavoriteFolderDialog(
  BuildContext context, {
  required String title,
  String initialName = '',
  FavoriteFolderColor initialColor = FavoriteFolderColor.white,
}) async {
  var selectedColor = initialColor;
  final name = await showDialog<String>(
    context: context,
    barrierColor: AppColors.scrim.withValues(alpha: 0.65),
    builder: (_) => StatefulBuilder(
      builder: (context, setDialogState) {
        return PlateInputDialog(
          title: title,
          hintText: '폴더 이름을 입력하세요',
          initialValue: initialName,
          maxLength: 24,
          emptyErrorText: '폴더 이름을 입력해 주세요.',
          bottomContent: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final option in FavoriteFolderColor.values)
                _FolderColorButton(
                  option: option,
                  isSelected: selectedColor == option,
                  onTap: () {
                    setDialogState(() {
                      selectedColor = option;
                    });
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
  if (name == null) return null;
  return (name: name, color: selectedColor);
}

class _FolderColorButton extends StatelessWidget {
  const _FolderColorButton({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final FavoriteFolderColor option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${option.label} 색상',
      child: GestureDetector(
        key: Key('folder_color_${option.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.fast,
              curve: AppMotion.standardCurve,
              width: isSelected ? 28 : 24,
              height: isSelected ? 28 : 24,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: isSelected
                    ? Border.all(
                        color: option.color,
                        width: 1.5,
                      )
                    : null,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: option.color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.scrim.withValues(alpha: 0.25),
                    width: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
