import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_models.dart';
import '../core/app_theme.dart';

double responsivePagePadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 420) return 14;
  if (width < 700) return 18;
  return 24;
}

/// Keeps short labels fully visible inside narrow one-line areas such as an
/// app bar or a compact card. The text is only scaled down when it cannot fit;
/// it is never replaced with an ellipsis.
class AppFitText extends StatelessWidget {
  const AppFitText(
    this.data, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.alignment = Alignment.centerLeft,
  });

  final String data;
  final TextStyle? style;
  final TextAlign textAlign;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        data,
        maxLines: 1,
        softWrap: false,
        textAlign: textAlign,
        style: style,
      ),
    );
  }
}

/// Gives form controls their preferred desktop width while allowing them to
/// shrink to the exact available width on small phones.
class ResponsiveFieldBox extends StatelessWidget {
  const ResponsiveFieldBox({
    super.key,
    required this.child,
    this.maxWidth = 280,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}

/// Prevents long titles from being squeezed by badges or action buttons. On a
/// phone, trailing content moves below the subtitle and can wrap naturally.
class ResponsiveListTile extends StatelessWidget {
  const ResponsiveListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.contentPadding = EdgeInsets.zero,
    this.breakpoint = 520,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final EdgeInsetsGeometry contentPadding;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (trailing == null || constraints.maxWidth >= breakpoint) {
          return ListTile(
            contentPadding: contentPadding,
            leading: leading,
            title: title,
            subtitle: subtitle,
            trailing: trailing,
          );
        }
        return Padding(
          padding: contentPadding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (leading != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: leading!,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      child: title,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      DefaultTextStyle.merge(
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.muted,
                        ),
                        child: subtitle!,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerLeft, child: trailing!),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AppPageBackground extends StatelessWidget {
  const AppPageBackground({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = 1400,
    this.scrollable = true,
    this.onRefresh,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;
  final bool scrollable;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.all(responsivePagePadding(context)),
          child: child,
        ),
      ),
    );
    final scrollView = SingleChildScrollView(
      physics: onRefresh == null
          ? null
          : const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
      child: content,
    );
    final pageBody = !scrollable
        ? content
        : onRefresh == null
        ? scrollView
        : RefreshIndicator(
            color: AppColors.primaryDark,
            backgroundColor: Colors.white,
            onRefresh: onRefresh!,
            child: scrollView,
          );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2FBF5), Color(0xFFF8FCF9), Color(0xFFEDF8F1)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            top: -90,
            right: -70,
            child: _SoftOrb(size: 260, color: AppColors.mint),
          ),
          const Positioned(
            bottom: -110,
            left: -90,
            child: _SoftOrb(size: 290, color: AppColors.lime),
          ),
          pageBody,
        ],
      ),
    );
  }
}

class _SoftOrb extends StatelessWidget {
  const _SoftOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: .26),
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 420 ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDDF5E7), Color(0xFFF4FBE4)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: .9)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: .08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 650;
          final copy = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          );
          final actionBar = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: actions
                .map(
                  (action) => ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: action,
                  ),
                )
                .toList(),
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                copy,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  actionBar,
                ],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: copy),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: 20),
                Flexible(child: actionBar),
              ],
            ],
          );
        },
      ),
    );
  }
}

class BulkDeleteButton extends StatelessWidget {
  const BulkDeleteButton({
    super.key,
    required this.count,
    required this.onPressed,
  });

  final int count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return FilledButton.tonalIcon(
      onPressed: count == 0 ? null : onPressed,
      style: FilledButton.styleFrom(
        foregroundColor: error,
        backgroundColor: error.withValues(alpha: .10),
      ),
      icon: const Icon(Icons.delete_sweep_outlined),
      label: Text(count == 0 ? 'Hapus Terpilih' : 'Hapus ($count)'),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(20),
  });

  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: .065),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: MediaQuery.sizeOf(context).width < 420
            ? const EdgeInsets.all(16)
            : padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final heading = Row(
                    children: [
                      Container(
                        width: 4,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title!,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  );
                  if (trailing != null && constraints.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        const SizedBox(height: 10),
                        Align(alignment: Alignment.centerLeft, child: trailing),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      if (trailing != null) ...[
                        const SizedBox(width: 12),
                        trailing!,
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      width: width < 520 ? double.infinity : 245,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFF0FAF4)],
          ),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: .065),
              blurRadius: 22,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: AppColors.primaryDark),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final positive = const {
      'Aktif',
      'Published',
      'Lunas',
      'Tercatat',
      'SUPERUSER',
      'Sukses',
    }.contains(label);
    final upcoming = label == 'Akan datang';
    final backgroundColor = positive
        ? AppColors.mintLight
        : upcoming
        ? const Color(0xFFE8F1FF)
        : const Color(0xFFFFF3D6);
    final borderColor = positive
        ? AppColors.mint
        : upcoming
        ? const Color(0xFF9EC5FE)
        : const Color(0xFFF2D68C);
    final textColor = positive
        ? AppColors.primaryDark
        : upcoming
        ? const Color(0xFF174EA6)
        : Colors.orange.shade900;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.visible,
        softWrap: false,
        textAlign: TextAlign.center,
        style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.message = 'Belum ada data.'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 42,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 10),
            Text(message),
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 42),
            const SizedBox(height: 10),
            Text(message),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.icon,
    this.suffixIcon,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.readOnly = false,
    this.validator,
    this.onTap,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final int maxLines;
  final bool readOnly;
  final String? Function(String?)? validator;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: maxLines,
      readOnly: readOnly,
      onTap: onTap,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorMaxLines: 3,
        helperMaxLines: 3,
        prefixIcon: icon == null ? null : Icon(icon),
        suffixIcon: suffixIcon,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya, lanjutkan',
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ) ??
      false;
}

Future<Map<String, String>?> showFeatureForm(
  BuildContext context, {
  required String title,
  required List<InputSpec> fields,
  String submitLabel = 'Simpan',
}) {
  return showDialog<Map<String, String>>(
    context: context,
    builder: (_) => FeatureFormDialog(
      title: title,
      fields: fields,
      submitLabel: submitLabel,
    ),
  );
}

class FeatureFormDialog extends StatefulWidget {
  const FeatureFormDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.submitLabel,
  });

  final String title;
  final List<InputSpec> fields;
  final String submitLabel;

  @override
  State<FeatureFormDialog> createState() => _FeatureFormDialogState();
}

class _FeatureFormDialogState extends State<FeatureFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers;
  late final Map<String, String?> _selections;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final field in widget.fields)
        field.label: TextEditingController(text: field.initialValue),
    };
    _selections = {
      for (final field in widget.fields.where(
        (field) => field.kind == InputKind.select,
      ))
        field.label: field.initialValue,
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validator(InputSpec field, String? value) {
    if (field.required && (value == null || value.trim().isEmpty)) {
      return '${field.label} wajib diisi';
    }
    if (value == null || value.isEmpty) return null;
    if (field.kind == InputKind.email && !value.contains('@')) {
      return 'Format email tidak valid';
    }
    if (field.kind == InputKind.number &&
        num.tryParse(value.replaceAll('.', '')) == null) {
      return 'Masukkan angka yang valid';
    }
    if (field.kind == InputKind.password && value.length < 6) {
      return 'Password minimal 6 karakter';
    }
    if (field.kind == InputKind.date && DateTime.tryParse(value) == null) {
      return 'Pilih tanggal yang valid';
    }
    return null;
  }

  Future<void> _pickDate(InputSpec field) async {
    final now = DateTime.now();
    final firstDate = DateTime(1900);
    final lastDate = DateTime(now.year, now.month, now.day);
    final parsed = DateTime.tryParse(_controllers[field.label]!.text);
    var initialDate = parsed ?? DateTime(now.year - 12, now.month, now.day);
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Pilih ${field.label}',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (selected == null || !mounted) return;
    _controllers[field.label]!.text =
        '${selected.year.toString().padLeft(4, '0')}-'
        '${selected.month.toString().padLeft(2, '0')}-'
        '${selected.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final compact = viewport.width < 650;
    final dialogWidth = compact ? viewport.width - 76 : 620.0;
    final fieldWidth = compact ? dialogWidth : 280.0;
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 40,
        vertical: compact ? 18 : 24,
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      title: Text(widget.title),
      content: SizedBox(
        width: dialogWidth,
        height: viewport.height * .65,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: widget.fields.map((field) {
                if (field.kind == InputKind.select) {
                  return SizedBox(
                    width: fieldWidth,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selections[field.label],
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: field.label,
                        helperText: field.helperText,
                        errorMaxLines: 3,
                        helperMaxLines: 3,
                        border: const OutlineInputBorder(),
                      ),
                      items: field.options
                          .map(
                            (option) => DropdownMenuItem(
                              value: option,
                              child: AppFitText(option),
                            ),
                          )
                          .toList(),
                      validator: (value) => _validator(field, value),
                      onChanged: (value) => _selections[field.label] = value,
                    ),
                  );
                }
                final isMultiline = field.kind == InputKind.multiline;
                final isDate = field.kind == InputKind.date;
                return SizedBox(
                  width: compact ? fieldWidth : (isMultiline ? 572 : 280),
                  child: TextFormField(
                    controller: _controllers[field.label],
                    obscureText: field.kind == InputKind.password,
                    maxLines: isMultiline ? 4 : 1,
                    readOnly: isDate,
                    onTap: isDate ? () => _pickDate(field) : null,
                    keyboardType: field.kind == InputKind.number
                        ? TextInputType.number
                        : field.kind == InputKind.email
                        ? TextInputType.emailAddress
                        : null,
                    inputFormatters: field.kind == InputKind.number
                        ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
                        : null,
                    decoration: InputDecoration(
                      labelText: field.label,
                      helperText: field.helperText,
                      errorMaxLines: 3,
                      helperMaxLines: 3,
                      suffixIcon: switch (field.kind) {
                        InputKind.upload => const Icon(
                          Icons.upload_file_outlined,
                        ),
                        InputKind.date => const Icon(
                          Icons.calendar_month_outlined,
                        ),
                        _ => null,
                      },
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) => _validator(field, value),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final result = <String, String>{};
            for (final field in widget.fields) {
              result[field.label] = field.kind == InputKind.select
                  ? (_selections[field.label] ?? '')
                  : _controllers[field.label]!.text;
            }
            Navigator.pop(context, result);
          },
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class LabeledValue extends StatelessWidget {
  const LabeledValue(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      width: width < 520 ? double.infinity : 220,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.mintLight.withValues(alpha: .7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 3),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
