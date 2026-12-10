import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Primary text field with NeosTheme design
class NeosTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final int? maxLines;
  final int? maxLength;
  final bool enabled;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final AutovalidateMode autovalidateMode;
  final bool isError;

  const NeosTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.keyboardType,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.textInputAction,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: TextStyle(
              color: neos.coldSilver,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          maxLines: maxLines,
          maxLength: maxLength,
          enabled: enabled,
          textInputAction: textInputAction,
          focusNode: focusNode,
          autovalidateMode: autovalidateMode,
          style: TextStyle(
            color: neos.coldSilver,
            fontSize: 16,
            fontFamily: 'SpaceGrotesk',
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: neos.coldSilverMuted,
              fontSize: 16,
              fontFamily: 'SpaceGrotesk',
            ),
            prefixIcon: prefixIcon != null
                ? IconTheme(
                    data: IconThemeData(color: neos.coldSilverMuted, size: 22),
                    child: prefixIcon!,
                  )
                : null,
            suffixIcon: suffixIcon,
            counterText: '',
            filled: true,
            fillColor: neos.graphite800,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: isError ? neos.signalRed : neos.electricPurple, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: neos.signalRed, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: neos.signalRed, width: 2),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
            ),
          ),
        ),
      ],
    );
  }
}

/// PIN input field with NeosTheme design
class NeosPinField extends StatefulWidget {
  final int length;
  final ValueChanged<String>? onCompleted;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;

  const NeosPinField({
    super.key,
    this.length = 6,
    this.onCompleted,
    this.onChanged,
    this.controller,
  });

  @override
  State<NeosPinField> createState() => _NeosPinFieldState();
}

class _NeosPinFieldState extends State<NeosPinField> {
  late List<TextEditingController> _controllers;
  late List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.length,
      (index) => TextEditingController(),
    );
    _focusNodes = List.generate(
      widget.length,
      (index) => FocusNode(),
    );

    if (widget.controller != null) {
      final text = widget.controller!.text;
      for (int i = 0; i < text.length && i < widget.length; i++) {
        _controllers[i].text = text[i];
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.length == 1 && index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    final pin = _controllers.map((c) => c.text).join();
    widget.onChanged?.call(pin);

    if (pin.length == widget.length) {
      widget.onCompleted?.call(pin);
      if (widget.controller != null) {
        widget.controller!.text = pin;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(widget.length, (index) {
        return SizedBox(
          width: 48,
          height: 56,
          child: TextField(
            controller: _controllers[index],
            focusNode: _focusNodes[index],
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 1,
            style: TextStyle(
              color: neos.coldSilver,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              fontFamily: 'JetBrainsMono',
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: neos.graphite800,
              contentPadding: EdgeInsets.zero,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(neos.radiusLg),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(neos.radiusLg),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(neos.radiusLg),
                borderSide: BorderSide(color: neos.electricPurple, width: 2),
              ),
            ),
            onChanged: (value) => _onChanged(value, index),
          ),
        );
      }),
    );
  }
}

/// Search field with NeosTheme design
class NeosSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final bool autoFocus;

  const NeosSearchField({
    super.key,
    this.controller,
    this.hint = 'Поиск...',
    this.onChanged,
    this.onClear,
    this.autoFocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return TextField(
      controller: controller,
      autofocus: autoFocus,
      onChanged: onChanged,
      style: TextStyle(
        color: neos.coldSilver,
        fontSize: 16,
        fontFamily: 'SpaceGrotesk',
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: neos.coldSilverMuted,
          fontSize: 16,
          fontFamily: 'SpaceGrotesk',
        ),
        prefixIcon: Icon(
          Icons.search,
          color: neos.coldSilverMuted,
          size: 22,
        ),
        suffixIcon: controller != null && controller!.text.isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.clear,
                  color: neos.coldSilverMuted,
                  size: 22,
                ),
                onPressed: () {
                  controller?.clear();
                  onClear?.call();
                  onChanged?.call('');
                },
              )
            : null,
        filled: true,
        fillColor: neos.graphite800,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(neos.radiusLg),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(neos.radiusLg),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(neos.radiusLg),
          borderSide: BorderSide(color: neos.electricPurple, width: 2),
        ),
      ),
    );
  }
}