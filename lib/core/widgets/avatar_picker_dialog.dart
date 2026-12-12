import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/picked_photo.dart';
import '../services/photo_picker.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';

/// Вибір фото профілю: фото з камери чи галереї пристрою (повертається
/// [PickedPhoto] для завантаження у сховище), готові аватари або власне
/// HTTPS-посилання (повертається String). null – вибір скасовано.
class AvatarPickerDialog extends StatefulWidget {
  final String? currentUrl;

  const AvatarPickerDialog({super.key, this.currentUrl});

  static const presets = <String>[
    'https://api.dicebear.com/9.x/adventurer/png?seed=Monstera&size=256',
    'https://api.dicebear.com/9.x/adventurer/png?seed=Ficus&size=256',
    'https://api.dicebear.com/9.x/adventurer/png?seed=Aloe&size=256',
    'https://api.dicebear.com/9.x/adventurer/png?seed=Cactus&size=256',
    'https://api.dicebear.com/9.x/adventurer/png?seed=Fern&size=256',
    'https://api.dicebear.com/9.x/adventurer/png?seed=Orchid&size=256',
  ];

  static Future<Object?> show(BuildContext context, {String? currentUrl}) {
    return showDialog<Object>(
      context: context,
      builder: (_) => AvatarPickerDialog(currentUrl: currentUrl),
    );
  }

  @override
  State<AvatarPickerDialog> createState() => _AvatarPickerDialogState();
}

class _AvatarPickerDialogState extends State<AvatarPickerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _urlController = TextEditingController(
    text: AvatarPickerDialog.presets.contains(widget.currentUrl) ? '' : widget.currentUrl,
  );
  late String? _selected = widget.currentUrl;
  /// 0 – пристрій, 1 – готові аватари, 2 – посилання.
  int _mode = 0;
  bool get _customMode => _mode == 2;
  String? _preview;
  bool _previewFailed = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _showPreview() {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _preview = _urlController.text.trim();
      _previewFailed = false;
    });
  }

  void _save() {
    if (_customMode) {
      if (_preview == null || _previewFailed) return;
      Navigator.of(context).pop(_preview);
    } else if (_selected != null) {
      Navigator.of(context).pop(_selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = switch (_mode) {
      0 => false,
      2 => _preview != null && !_previewFailed,
      _ => _selected != null && _selected != widget.currentUrl,
    };

    return AlertDialog(
      title: const Text('Фото профілю'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Фото')),
                  ButtonSegment(value: 1, label: Text('Готові')),
                  ButtonSegment(value: 2, label: Text('URL')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 16),
              switch (_mode) {
                0 => _buildDevice(),
                1 => _buildPresets(),
                _ => _buildCustom(),
              },
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Скасувати')),
        FilledButton(onPressed: canSave ? _save : null, child: const Text('Зберегти')),
      ],
    );
  }

  Future<void> _pickFrom(ImageSource source) async {
    try {
      final photo = await PhotoPicker.pick(source, maxSize: 512);
      if (photo != null && mounted) Navigator.of(context).pop(photo);
    } catch (_) {
      if (mounted) setState(() => _deviceError = true);
    }
  }

  bool _deviceError = false;

  Widget _buildDevice() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Фото буде завантажено у хмарне сховище', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _pickFrom(ImageSource.camera),
          icon: const Icon(Icons.photo_camera),
          label: const Text('Зробити фото'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _pickFrom(ImageSource.gallery),
          icon: const Icon(Icons.image),
          label: const Text('Обрати з галереї'),
        ),
        if (_deviceError) ...[
          const SizedBox(height: 8),
          const Text('Не вдалося отримати фото з пристрою', style: TextStyle(color: AppColors.error)),
        ],
      ],
    );
  }

  Widget _buildPresets() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        for (final url in AvatarPickerDialog.presets)
          GestureDetector(
            onTap: () => setState(() => _selected = url),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _selected == url ? AppColors.primary : Colors.transparent,
                  width: 3,
                ),
              ),
              child: CircleAvatar(
                radius: 34,
                backgroundColor: AppColors.primaryContainer,
                foregroundImage: NetworkImage(url),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCustom() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            validator: Validators.photoUrl,
            decoration: InputDecoration(
              labelText: 'HTTPS-посилання на зображення',
              suffixIcon: IconButton(
                tooltip: 'Переглянути',
                icon: const Icon(Icons.visibility),
                onPressed: _showPreview,
              ),
            ),
            onChanged: (_) => setState(() => _preview = null),
            onFieldSubmitted: (_) => _showPreview(),
          ),
          const SizedBox(height: 16),
          Center(
            child: _preview == null
                ? const Text('Натисніть 👁, щоб переглянути фото',
                    style: TextStyle(color: AppColors.muted))
                : ClipOval(
                    child: Image.network(
                      _preview!,
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const SizedBox(
                              width: 120,
                              height: 120,
                              child: Center(child: CircularProgressIndicator()),
                            ),
                      errorBuilder: (_, _, _) {
                        if (!_previewFailed) {
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => mounted ? setState(() => _previewFailed = true) : null,
                          );
                        }
                        return const SizedBox(
                          width: 120,
                          height: 120,
                          child: Center(
                            child: Text('Не вдалося\nзавантажити',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.error)),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
