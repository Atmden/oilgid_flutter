import 'package:dropdown_search/dropdown_search.dart';
import 'package:material_ui/material_ui.dart';
// dropdown_search ещё на package:flutter/material.dart: его поля ждут
// InputDecoration оттуда, а не из material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as legacy
    show InputDecoration, Material, MaterialType, UnderlineInputBorder;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/car_mark_provider.dart';
import '../../domain/entities/car_mark.dart';
import '../../../../themes/app_colors.dart';

class CarMarkDropdown extends ConsumerWidget {
  const CarMarkDropdown({super.key, this.value, this.onChanged});

  final CarMark? value;
  final ValueChanged<CarMark?>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return legacy.Material(
      // InkWell внутри поля dropdown_search ищет Material из flutter/material.dart.
      type: legacy.MaterialType.transparency,
      child: DropdownSearch<CarMark>(
        selectedItem: value,
        // Используем встроенную пагинацию DropdownSearch
        items: (String? filter, LoadProps? loadProps) async {
          final skip = loadProps?.skip ?? 0;
          final take = loadProps?.take ?? 25;
          final page = (skip ~/ take) + 1;
          return ref
              .read(carMarkRepositoryProvider)
              .getCarMarks(search: filter, page: page, perPage: take);
        },
        // Как отображать объект в виде текста
        itemAsString: (CarMark mark) => mark.name,
        // Как сравнивать два объекта (обычно по id)
        compareFn: (CarMark a, CarMark b) => a.id == b.id,

        popupProps: PopupProps.modalBottomSheet(
          showSearchBox: true,
          scrollbarProps: const ScrollbarProps(
            thumbVisibility: true,
            thickness: 10,
            radius: Radius.circular(8),
            thumbColor: AppColors.border,
          ),
          modalBottomSheetProps: const ModalBottomSheetProps(
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.white,
          ),
          containerBuilder: (context, child) => SafeArea(child: child),
          searchFieldProps: TextFieldProps(
            decoration: legacy.InputDecoration(
              border: legacy.UnderlineInputBorder(),
              hintText: 'Введите марку для поиска',
              hintStyle: TextStyle(color: Colors.grey),
              filled: true,
              fillColor: Colors.white,
              prefixIcon: Icon(Icons.search),
              prefixIconColor: Colors.grey,
              prefixIconConstraints: BoxConstraints(minWidth: 40),
            ),
          ),
          // Включаем встроенный infinite scroll + серверный поиск
          disableFilter: true,
          infiniteScrollProps: const InfiniteScrollProps(
            loadProps: LoadProps(take: 25),
          ),
        ),
        decoratorProps: const DropDownDecoratorProps(
          decoration: legacy.InputDecoration(labelText: 'Марка автомобиля'),
        ),
        onChanged: onChanged,
      ),
    );
  }
}
