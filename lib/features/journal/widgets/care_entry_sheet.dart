import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/models/care_entry.dart';
import '../../../core/data/models/plant.dart';
import '../../../core/data/repositories/file_storage_repository.dart';
import '../../../core/data/repositories/garden_repository.dart';
import '../../../core/services/photo_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/care_type_style.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/plant_image.dart';
import '../../plants/widgets/form_parts.dart';
import '../bloc/care_entry_form_bloc.dart';
import '../bloc/journal_bloc.dart';
import '../care_actions.dart';

enum _SheetResult { saved, deleted }

/// ФВ-8 (Create, Update, Delete). Нижня панель із формою запису журналу:
/// тип процедури, рослина, дата й час, нотатка, фото. Збереження й
/// завантаження фото у сховище виконує [CareEntryFormBloc].
class CareEntrySheet extends StatefulWidget {
  final CareEntry? entry;
  final String? plantId;
  final List<Plant> plants;

  const CareEntrySheet._({this.entry, this.plantId, required this.plants});

  /// Новий запис (за потреби – для рослини [plantId]) або редагування [entry].
  static Future<void> show(BuildContext context, {CareEntry? entry, String? plantId}) async {
    final plants = context.read<JournalBloc>().state.plants;
    if (plants.isEmpty) {
      context.showMessage('Спершу додайте рослину до каталогу', isError: true);
      return;
    }
    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => BlocProvider(
        create: (context) => CareEntryFormBloc(
          garden: context.read<GardenRepository>(),
          storage: context.read<FileStorageRepository>(),
          entry: entry,
        ),
        child: CareEntrySheet._(entry: entry, plantId: plantId, plants: plants),
      ),
    );
    if (!context.mounted) return;
    switch (result) {
      case _SheetResult.saved:
        context.showMessage(entry == null ? 'Запис додано до журналу' : 'Запис оновлено');
      case _SheetResult.deleted:
        final plant = plants.where((p) => p.id == entry!.plantId).firstOrNull;
        CareActions.delete(context, entry!, plantName: plant?.name);
      case null:
        break;
    }
  }

  @override
  State<CareEntrySheet> createState() => _CareEntrySheetState();
}

class _CareEntrySheetState extends State<CareEntrySheet> {
  late CareType _type = widget.entry?.type ?? CareType.watering;
  late String _plantId = widget.entry?.plantId ?? widget.plantId ?? widget.plants.first.id;
  late DateTime _date = widget.entry?.performedAt ?? DateTime.now();
  late final _notesController = TextEditingController(text: widget.entry?.notes);

  bool get _isNew => widget.entry == null;

  Plant get _plant => widget.plants.firstWhere((p) => p.id == _plantId, orElse: () => widget.plants.first);

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date != null) setState(() => _date = DateTime(date.year, date.month, date.day, _date.hour, _date.minute));
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (time != null) setState(() => _date = DateTime(_date.year, _date.month, _date.day, time.hour, time.minute));
  }

  /// Джерело фото: камера чи галерея пристрою або бібліотека застосунку.
  Future<void> _pickPhoto() async {
    final bloc = context.read<CareEntryFormBloc>();
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Камера'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('Галерея'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.collections),
              title: const Text('Бібліотека застосунку'),
              onTap: () => Navigator.pop(context, 'library'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    if (source == 'library') {
      final asset = await PlantPhotoPicker.show(context, selected: bloc.state.photoUrl);
      if (asset != null) bloc.add(CareEntryLibraryPhotoChosen(asset));
      return;
    }
    try {
      final photo = await PhotoPicker.pick(source == 'camera' ? ImageSource.camera : ImageSource.gallery);
      if (photo != null) bloc.add(CareEntryPhotoPicked(photo));
    } catch (_) {
      if (mounted) context.showMessage('Не вдалося отримати фото з пристрою', isError: true);
    }
  }

  void _save() {
    final draft = CareEntry(
      id: widget.entry?.id ?? '',
      plantId: _plantId,
      type: _type,
      performedAt: _date,
      notes: _notesController.text.trim(),
    );
    context.read<CareEntryFormBloc>().add(CareEntrySubmitted(draft));
  }

  void _onStatus(BuildContext context, CareEntryFormState state) {
    if (state.status == CareEntryFormStatus.success) {
      Navigator.pop(context, _SheetResult.saved);
    } else if (state.status == CareEntryFormStatus.failure) {
      context.showMessage(state.error!, isError: true);
    }
  }

  /// «Наступний полив буде заплановано на …» для процедур із періодичністю.
  String? get _nextHint {
    final interval = switch (_type) {
      CareType.watering => _plant.wateringIntervalDays,
      CareType.fertilizing => _plant.fertilizingIntervalDays,
      _ => null,
    };
    if (interval == null) return null;
    final next = DateFormatUa.addDays(_date, interval);
    final what = _type == CareType.watering
        ? 'Наступний полив буде заплановано'
        : 'Наступне підживлення буде заплановано';
    return '$what на ${DateFormatUa.date(next)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CareEntryFormBloc>().state;
    return BlocListener<CareEntryFormBloc, CareEntryFormState>(
      listenWhen: (prev, curr) => prev.status != curr.status,
      listener: _onStatus,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? 'Новий запис' : 'Редагування запису',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Закрити',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Тип процедури',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in CareType.values)
                    ChoiceChip(
                      avatar: Icon(t.icon, color: t.color, size: 18),
                      label: Text(t.label),
                      selected: _type == t,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _plantId,
                decoration: const InputDecoration(labelText: 'Рослина'),
                items: [
                  for (final p in widget.plants)
                    DropdownMenuItem(
                      value: p.id,
                      child: Row(
                        children: [
                          PlantImage(p.image, width: 32, height: 32, borderRadius: BorderRadius.circular(16)),
                          const SizedBox(width: 12),
                          Text(p.name, style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _plantId = v ?? _plantId),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Дата', suffixIcon: Icon(Icons.calendar_today)),
                        child: Text(DateFormatUa.date(_date), style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: InkWell(
                      onTap: _pickTime,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Час'),
                        child: Text(DateFormatUa.time(_date), style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Нотатка', hintText: 'Напр., 500 мл, ґрунт був сухий'),
              ),
              if (state.hasPhoto) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (state.newPhoto case final photo?)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(photo.bytes, width: 64, height: 64, fit: BoxFit.cover),
                      )
                    else
                      PlantImage(state.photoUrl, width: 64, height: 64, borderRadius: BorderRadius.circular(12)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        state.newPhoto != null ? 'Нове фото – завантажиться під час збереження' : 'Фото до запису',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Прибрати фото',
                      onPressed: state.isBusy
                          ? null
                          : () => context.read<CareEntryFormBloc>().add(const CareEntryPhotoRemoved()),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: state.isBusy ? null : _pickPhoto,
                        icon: const Icon(Icons.photo_camera),
                        label: Text(
                          state.hasPhoto ? 'Змінити фото' : 'Додати фото',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: state.isBusy ? null : _save,
                        icon: state.isBusy
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.check),
                        label: Text(switch (state.status) {
                          CareEntryFormStatus.uploadingPhoto => 'Фото…',
                          CareEntryFormStatus.saving => 'Збереження…',
                          _ => 'Зберегти',
                        }, style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_nextHint case final hint?) ...[
                const SizedBox(height: 12),
                Center(
                  child: Text(hint, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ),
              ],
              if (!_isNew) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: () => Navigator.pop(context, _SheetResult.deleted),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Видалити запис'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
