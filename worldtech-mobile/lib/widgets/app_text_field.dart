import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.hint,
    this.controller,
    this.icon,
    this.obscure = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.enabled = true,
    this.height = 56,
    this.inputFormatters,
  });

  final String hint;
  final TextEditingController? controller;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final double height;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscured = widget.obscure;

  OutlineInputBorder _border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: TextFormField(
        controller: widget.controller,
        obscureText: _obscured,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        onChanged: widget.onChanged,
        enabled: widget.enabled,
        validator: widget.validator,
        inputFormatters: widget.inputFormatters,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.ink,
        ),
        cursorColor: AppColors.blue,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: AppColors.muted.withValues(alpha: 0.75),
          ),
          filled: true,
          fillColor: AppColors.fieldFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 17),
          prefixIcon: widget.icon == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 16, right: 10),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: AppColors.blue.withValues(alpha: 0.75),
                  ),
                ),
          prefixIconConstraints: const BoxConstraints(minWidth: 0),
          suffixIcon: widget.obscure
              ? Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: IconButton(
                    onPressed: () => setState(() => _obscured = !_obscured),
                    icon: Icon(
                      _obscured
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.muted.withValues(alpha: 0.8),
                    ),
                    splashRadius: 20,
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(minWidth: 0),
          border: _border(AppColors.border, 1.2),
          enabledBorder: _border(AppColors.border, 1.2),
          focusedBorder: _border(AppColors.blue, 1.5),
          errorBorder: _border(const Color(0xFFE5484D), 1.2),
          focusedErrorBorder: _border(const Color(0xFFE5484D), 1.5),
          errorStyle: const TextStyle(
            fontSize: 11,
            height: 1.1,
            color: Color(0xFFE5484D),
          ),
        ),
      ),
    );
  }
}

class CountryCode {
  const CountryCode(this.flag, this.code);

  final String flag;
  final String code;

  String get label => '$flag $code';
}

const List<CountryCode> kCountryCodes = [
  CountryCode('🇫🇷', '+33'),
  CountryCode('🇧🇪', '+32'),
  CountryCode('🇨🇭', '+41'),
  CountryCode('🇨🇦', '+1'),
  CountryCode('🇲🇦', '+212'),
  CountryCode('🇹🇳', '+216'),
  CountryCode('🇩🇿', '+213'),
  CountryCode('🇸🇳', '+221'),
  CountryCode('🇨🇮', '+225'),
];

class CountryCodeField extends StatelessWidget {
  const CountryCodeField({
    super.key,
    required this.value,
    required this.onChanged,
    this.height = 56,
  });

  final CountryCode value;
  final ValueChanged<CountryCode> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<CountryCode>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: AppColors.muted,
          ),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
            fontFamily: 'Poppins',
          ),
          items: kCountryCodes
              .map(
                (country) => DropdownMenuItem<CountryCode>(
                  value: country,
                  child: Text(country.label),
                ),
              )
              .toList(),
          onChanged: (country) {
            if (country != null) onChanged(country);
          },
        ),
      ),
    );
  }
}

class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    required this.country,
    required this.onCountryChanged,
    this.validator,
  });

  final TextEditingController controller;
  final CountryCode country;
  final ValueChanged<CountryCode> onCountryChanged;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CountryCodeField(value: country, onChanged: onCountryChanged),
        const SizedBox(width: 10),
        Expanded(
          child: AppTextField(
            controller: controller,
            hint: 'Numéro de téléphone',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: validator,
          ),
        ),
      ],
    );
  }
}
