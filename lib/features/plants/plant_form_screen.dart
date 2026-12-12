import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/data/models/plant.dart';
import '../../core/data/repositories/file_storage_repository.dart';
import '../../core/data/repositories/garden_repository.dart';
import '../../core/services/photo_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/plant_image.dart';
import 'bloc/plant_form_bloc.dart';
import 'widgets/form_parts.dart';

/// ФВ-5, ФВ-7 (Create, Update). Форма нової рослини або редагування існуючої.
/// Значення полів – ефемерний стан форми (StatefulWidget), а фото та процес
/// збереження у Firestore і хмарне сховище – стан [PlantFormBloc].
class PlantFormScreen extends StatelessWidget {
  /// null – створення нової рослини.
  final Plant? plant;

  const PlantFormScreen({super.key, this.plant});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PlantFormBloc(
        garden: context.read<GardenRepository>(),
        storage: context.read<FileStorageRepository>(),
        plant: plant,
      ),
      child: _PlantFormView(plant: plant),
    );
  }
}

class _PlantFormView extends StatefulWidget {
  final Plant? plant;

  const _PlantFormView({this.plant});

  @override
  State<_PlantFormView> createState() => _PlantFormViewState();
}

class _PlantFormViewState extends State<_PlantFormView> {
  final _formKey = GlobalKey<FormState>();
  late final Plant _initial = widget.plant ?? Plant(id: '', name: '', acquiredAt: DateFormatUa.dayOf(DateTime.now()));
  late final _nameController = TextEditingController(text: _initial.name);
  late final _speciesController = TextEditingController(text: _initial.species);
  late final _notesController = TextEditingController(text: _initial.notes);
  late String _location = _initial.location;
  late DateTime _acquiredAt = _initial.acquiredAt;
  late int _watering = _initial.wateringIntervalDays;
  late int _feeding = _initial.fertilizingIntervalDays ?? 0;
  late LightLevel _light = _initial.light;
  late RangeValues _temperature = RangeValues(_initial.temperatureMin.toDouble(), _initial.temperatureMax.toDouble());

  bool get _isNew => widget.plant == null;

  @override
  void dispose() {
    _nameController.dispose();
    _speciesController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Plant _buildPlant() => _initial.copyWith(
    name: _nameController.text.trim(),
    species: _speciesController.text.trim(),
    location: _location,
    acquiredAt: _acquiredAt,
    wateringIntervalDays: _watering,
    fertilizingIntervalDays: () => _feeding == 0 ? null : _feeding,
    light: _light,
    temperatureMin: _temperature.start.round(),
    temperatureMax: _temperature.end.round(),
    notes: _notesController.text.trim(),
  );

  bool get _dirty => _buildPlant() != _initial || context.read<PlantFormBloc>().state.photoChanged;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    context.read<PlantFormBloc>().add(PlantFormSubmitted(_buildPlant()));
  }

  /// Результат збереження: закрити форму або показати помилку.
  void _onStatus(BuildContext context, PlantFormState state) {
    if (state.status == PlantFormStatus.success) {
      Navigator.of(context).pop();
      context.showMessage(_isNew ? 'Рослину «${state.saved!.name}» додано' : 'Зміни збережено');
    } else if (state.status == PlantFormStatus.failure) {
      context.showMessage(state.error!, isError: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _acquiredAt,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Дата появи рослини',
    );
    if (date != null) setState(() => _acquiredAt = date);
  }

  /// Камера або галерея пристрою (image_picker).
  Future<void> _pickFrom(ImageSource source) async {
    final bloc = context.read<PlantFormBloc>();
    try {
      final photo = await PhotoPicker.pick(source);
      if (photo != null) bloc.add(PlantFormPhotoPicked(photo));
    } catch (_) {
      if (mounted) context.showMessage('Не вдалося отримати фото з пристрою', isError: true);
    }
  }

  /// Зображення з бібліотеки застосунку.
  Future<void> _pickFromLibrary() async {
    final bloc = context.read<PlantFormBloc>();
    final image = await PlantPhotoPicker.show(context, selected: bloc.state.photoUrl);
    if (image != null) bloc.add(PlantFormLibraryPhotoChosen(image));
  }

  /// Закриття форми зі змінами – з підтвердженням.
  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Скасувати зміни?'),
        content: const Text('Введені дані не буде збережено.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Продовжити')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Скасувати зміни')),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PlantFormBloc>().state;
    return BlocListener<PlantFormBloc, PlantFormState>(
      listenWhen: (prev, curr) => prev.status != curr.status,
      listener: _onStatus,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || state.isBusy) return;
          _dirty ? _confirmDiscard() : Navigator.of(context).pop();
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            leading: IconButton(
              tooltip: 'Закрити',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text(_isNew ? 'Нова рослина' : 'Редагування', style: const TextStyle(fontSize: 24)),
            actions: [
              if (state.isBusy)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else
                TextButton(
                  onPressed: _save,
                  child: const Text('Зберегти', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(width: 8),
            ],
            bottom: state.isBusy
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(28),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        state.status == PlantFormStatus.uploadingPhoto ? 'Завантаження фото у сховище…' : 'Збереження…',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ),
                  )
                : null,
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const Text(
                  'Фото рослини',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.muted),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _PhotoPreview(
                      state: state,
                      onTap: state.isBusy ? null : _pickFromLibrary,
                      onRemove: state.isBusy
                          ? null
                          : () => context.read<PlantFormBloc>().add(const PlantFormPhotoRemoved()),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PhotoSourceTile(
                        icon: Icons.photo_camera,
                        label: 'Камера',
                        onTap: () => _pickFrom(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PhotoSourceTile(
                        icon: Icons.image,
                        label: 'Галерея',
                        onTap: () => _pickFrom(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  autofocus: _isNew,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Назва *'),
                  style: const TextStyle(fontSize: 17),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return 'Введіть назву рослини';
                    if (text.length < 2) return 'Назва має містити щонайменше 2 символи';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _speciesController,
                  decoration: const InputDecoration(labelText: 'Вид (латинська назва)'),
                  style: const TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _location,
                        decoration: const InputDecoration(labelText: 'Розташування'),
                        items: [for (final l in Plant.locations) DropdownMenuItem(value: l, child: Text(l))],
                        onChanged: (v) => setState(() => _location = v ?? _location),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Дата появи',
                            suffixIcon: Icon(Icons.calendar_today),
                          ),
                          child: Text(DateFormatUa.date(_acquiredAt), style: const TextStyle(fontSize: 17)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('Правила догляду', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                CareRuleRow(
                  icon: Icons.water_drop,
                  color: AppColors.water,
                  background: AppColors.waterContainer,
                  title: 'Полив',
                  trailing: IntervalStepper(value: _watering, onChanged: (v) => setState(() => _watering = v)),
                ),
                CareRuleRow(
                  icon: Icons.science,
                  color: AppColors.primary,
                  background: const Color(0xFFD4EDD0),
                  title: 'Підживлення',
                  trailing: IntervalStepper(
                    value: _feeding,
                    min: 0,
                    max: 120,
                    onChanged: (v) => setState(() => _feeding = v),
                  ),
                ),
                CareRuleRow(
                  icon: Icons.wb_sunny,
                  color: AppColors.sun,
                  background: const Color(0xFFFFE9C7),
                  title: 'Освітлення',
                  trailing: const SizedBox.shrink(),
                ),
                SegmentedButton<LightLevel>(
                  segments: [for (final l in LightLevel.values) ButtonSegment(value: l, label: Text(l.label))],
                  selected: {_light},
                  onSelectionChanged: (s) => setState(() => _light = s.first),
                ),
                CareRuleRow(
                  icon: Icons.thermostat,
                  color: AppColors.error,
                  background: const Color(0xFFFDE0DE),
                  title: 'Температура',
                  trailing: Text(
                    '${_temperature.start.round()}–${_temperature.end.round()} °C',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                RangeSlider(
                  values: _temperature,
                  min: 5,
                  max: 35,
                  divisions: 30,
                  labels: RangeLabels('${_temperature.start.round()} °C', '${_temperature.end.round()} °C'),
                  onChanged: (v) => setState(() => _temperature = v),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Нотатки', alignLabelWithHint: true),
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Превʼю фото: нове фото з пристрою (ще не завантажене) або збережене.
class _PhotoPreview extends StatelessWidget {
  final PlantFormState state;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const _PhotoPreview({required this.state, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final hasPhoto = state.newPhoto != null || state.photoUrl != null;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 104,
        height: 104,
        child: Stack(
          children: [
            if (state.newPhoto case final photo?)
              ClipRRect(
                borderRadius: radius,
                child: Image.memory(photo.bytes, width: 104, height: 104, fit: BoxFit.cover),
              )
            else
              PlantImage(state.photoUrl, width: 104, height: 104, borderRadius: radius),
            if (state.status == PlantFormStatus.uploadingPhoto)
              Container(
                decoration: BoxDecoration(color: Colors.black38, borderRadius: radius),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: Colors.white),
              ),
            if (hasPhoto && onRemove != null)
              Positioned(
                right: 2,
                top: 2,
                child: _RoundIcon(icon: Icons.close, color: Colors.black54, onTap: onRemove),
              ),
            Positioned(
              right: 4,
              bottom: 4,
              child: _RoundIcon(icon: hasPhoto ? Icons.edit : Icons.add, color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _RoundIcon({required this.icon, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    );
  }
}
