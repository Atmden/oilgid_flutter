import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:oil_gid/features/car_marks/domain/entities/car_mark.dart';
import 'package:oil_gid/features/car_marks/presentation/widgets/car_mark_dropdown.dart';
import 'package:oil_gid/features/car_modifications/presentation/providers/car_modification_provider.dart';
import 'package:oil_gid/includes/attention_pulse.dart';
import 'package:oil_gid/themes/app_colors.dart';

import '../features/car_modifications/domain/entities/car_modification.dart';
import '../features/car_models/domain/entities/car_model.dart';
import '../features/car_models/presentation/widgets/car_model_dropdown.dart';
import '../features/car_generations/domain/entities/car_generation.dart';
import '../features/car_configurations/domain/entities/car_configuration.dart';
import '../features/car_generations/presentation/widgets/car_generation_dropdown.dart';
import '../features/car_configurations/presentation/widgets/car_configuration_dropdown.dart';
import '../features/car_modifications/presentation/widgets/car_modification_dropdown.dart';

class CarSelectScreen extends ConsumerStatefulWidget {
  const CarSelectScreen({super.key});

  @override
  ConsumerState<CarSelectScreen> createState() => _CarSelectScreenState();
}

class _CarSelectScreenState extends ConsumerState<CarSelectScreen> {
  CarMark? selectedCarMark;
  CarModel? selectedCarModel;
  CarGeneration? selectedCarGeneration;
  CarConfiguration? selectedCarConfiguration;
  CarModification? selectedCarModification;
  bool loading = false;

  static const _totalSteps = 5;

  int get _filledSteps => [
    selectedCarMark,
    selectedCarModel,
    selectedCarGeneration,
    selectedCarConfiguration,
    selectedCarModification,
  ].where((v) => v != null).length;

  /// Если у кузова единственный вариант двигателя — подставляем его сразу.
  Future<void> _autoSelectSingleModification(
    CarConfiguration configuration,
  ) async {
    try {
      final items = await ref
          .read(carModificationRepositoryProvider)
          .getCarModifications(
            markId: selectedCarMark!.id,
            modelId: selectedCarModel!.id,
            generationId: selectedCarGeneration!.id,
            configurationId: configuration.id,
            perPage: 2,
          );
      if (!mounted || items.length != 1) return;
      if (selectedCarConfiguration?.id != configuration.id ||
          selectedCarModification != null) {
        return;
      }
      setState(() => selectedCarModification = items.first);
    } catch (_) {
      // Не удалось загрузить — пользователь выберет вручную.
    }
  }

  Widget _buildStepIndicator() {
    final filled = _filledSteps;
    final done = filled == _totalSteps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          done ? 'Всё выбрано' : 'Шаг ${filled + 1} из $_totalSteps',
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(end: filled / _totalSteps),
          duration: const Duration(milliseconds: 350),
          builder: (context, value, _) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 6,
              backgroundColor: Colors.black12,
              color: AppColors.accent,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Выбор автомобиля'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStepIndicator(),
              const SizedBox(height: 16),
              // Фиксированное место под логотип: всегда есть в дереве, меняется только url
              Center(
                child: Builder(
                  builder: (_) {
                    final logo = selectedCarMark?.logo ?? '';
                    final photo = selectedCarConfiguration?.photo ?? '';

                    if (logo.isEmpty && photo.isEmpty) {
                      return SizedBox(
                        width: 120,
                        height: 120,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black12,
                            borderRadius: BorderRadius.circular(120),
                          ),
                          child: const Icon(
                            Icons.directions_car,
                            size: 48,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    }

                    if (logo.isNotEmpty && photo.isEmpty) {
                      return SizedBox(
                        width: 120,
                        height: 120,
                        child: CachedNetworkImage(
                          imageUrl: logo,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => const SizedBox(
                            width: 32,
                            height: 32,
                            child: CircularProgressIndicator(),
                          ),

                          errorWidget: (context, url, error) =>
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                ),
                                child: Icon(
                                  Icons.directions_car,
                                  size: 32,
                                  color: Colors.grey,
                                ),
                              ),
                        ),
                      );
                    }

                    return ClipRRect(
                      borderRadius: BorderRadius.circular(80),
                      child: SizedBox(
                        width: 290,
                        height: 170,
                        child: CachedNetworkImage(
                          imageUrl: photo,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => const SizedBox(
                            width: 32,
                            height: 32,
                            child: CircularProgressIndicator(),
                          ),

                          errorWidget: (context, url, error) =>
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                ),
                                child: Icon(
                                  Icons.directions_car,
                                  size: 32,
                                  color: Colors.grey,
                                ),
                              ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              CarMarkDropdown(
                value: selectedCarMark,
                onChanged: (mark) {
                  setState(() {
                    selectedCarMark = mark;
                    selectedCarModel = null;
                    selectedCarGeneration = null;
                    selectedCarConfiguration = null;
                    selectedCarModification = null;
                  });
                },
              ),

              const SizedBox(height: 16),
              if (selectedCarMark != null && selectedCarMark?.id != null)
                CarModelDropdown(
                  markId: selectedCarMark!.id,
                  value: selectedCarModel,
                  onChanged: (model) {
                    setState(() {
                      selectedCarModel = model;
                      selectedCarGeneration = null;
                      selectedCarConfiguration = null;
                      selectedCarModification = null;
                    });
                  },
                ),
              const SizedBox(height: 16),
              if (selectedCarModel != null)
                CarGenerationDropdown(
                  markId: selectedCarMark!.id,
                  modelId: selectedCarModel!.id,
                  value: selectedCarGeneration,
                  onChanged: (generation) {
                    setState(() {
                      selectedCarGeneration = generation;
                      selectedCarConfiguration = null;
                      selectedCarModification = null;
                    });
                  },
                ),
              const SizedBox(height: 16),
              if (selectedCarGeneration != null)
                CarConfigurationDropdown(
                  markId: selectedCarMark!.id,
                  modelId: selectedCarModel!.id,
                  generationId: selectedCarGeneration!.id,
                  value: selectedCarConfiguration,
                  onChanged: (configuration) {
                    setState(() {
                      selectedCarConfiguration = configuration;
                      selectedCarModification = null;
                    });
                    if (configuration != null) {
                      _autoSelectSingleModification(configuration);
                    }
                  },
                ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SizeTransition(
                    sizeFactor: animation,
                    alignment: Alignment.topCenter,
                    child: child,
                  ),
                ),
                child: selectedCarConfiguration == null
                    ? const SizedBox(width: double.infinity)
                    : AttentionPulse(
                        key: ValueKey(selectedCarConfiguration!.id),
                        active: selectedCarModification == null,
                        hint:
                            'Выберите объём двигателя и КПП, чтобы сохранить выбор',
                        child: CarModificationDropdown(
                          markId: selectedCarMark!.id,
                          modelId: selectedCarModel!.id,
                          generationId: selectedCarGeneration!.id,
                          configurationId: selectedCarConfiguration!.id,
                          value: selectedCarModification,
                          onChanged: (modification) {
                            setState(() {
                              selectedCarModification = modification;
                            });
                          },
                        ),
                      ),
              ),
              const SizedBox(height: 24),
              if (selectedCarModification != null)
                Center(
                  child: FilledButton(
                    onPressed: () async {
                      setState(() {
                        loading = true;
                      });
                      await _saveCarSelection(
                        selectedCarMark: selectedCarMark!,
                        selectedCarModel: selectedCarModel!,
                        selectedCarGeneration: selectedCarGeneration!,
                        selectedCarConfiguration: selectedCarConfiguration!,
                        selectedCarModification: selectedCarModification!,
                      );
                      setState(() {
                        loading = false;
                      });
                      Navigator.pushNamed(context, '/car_show_selected');
                    },
                    child: loading
                        ? const CircularProgressIndicator()
                        : const Text('Сохранить выбор'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _saveCarSelection({
  required CarMark selectedCarMark,
  required CarModel selectedCarModel,
  required CarGeneration selectedCarGeneration,
  required CarConfiguration selectedCarConfiguration,
  required CarModification selectedCarModification,
}) async {
  final box = Hive.box('user_cars');
  await box.add({
    'mark_id': selectedCarMark.id,
    'mark_name': selectedCarMark.name,
    'mark_cyrillic_name': selectedCarMark.cyrillic_name,
    'mark_year_from': selectedCarMark.year_from,
    'mark_year_to': selectedCarMark.year_to,
    'mark_country': selectedCarMark.country,
    'mark_logo': selectedCarMark.logo,
    'model_id': selectedCarModel.id,
    'model_name': selectedCarModel.name,
    'model_cyrillic_name': selectedCarModel.cyrillic_name,
    'model_year_from': selectedCarModel.year_from,
    'model_year_to': selectedCarModel.year_to,
    'generation_id': selectedCarGeneration.id,
    'generation_name': selectedCarGeneration.name,
    'generation_year_from': selectedCarGeneration.year_from,
    'generation_year_to': selectedCarGeneration.year_to,
    'configuration_id': selectedCarConfiguration.id,
    'configuration_name': selectedCarConfiguration.name,
    'configuration_body_type': selectedCarConfiguration.body_type,
    'configuration_doors_count': selectedCarConfiguration.doors_count,
    'configuration_photo': selectedCarConfiguration.photo,
    'modification_id': selectedCarModification.id,
    'modification_name': selectedCarModification.name,
  });
}
