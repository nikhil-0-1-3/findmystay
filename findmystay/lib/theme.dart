import 'package:flutter/material.dart';

const kDark = Color(0xFF0E4B49);
const kTeal = Color(0xFF0B9E7B);
const kMint = Color(0xFFB9F5DF);
const kMintBg = Color(0xFFE3F8F0);
const kInk = Color(0xFF1B2A2F);
const kGrey = Color(0xFF6B7A80);
const kField = Color(0xFFF3F5F7);

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool arrow;
  final Color color, fg;
  const PrimaryButton(this.label,
      {super.key,
      this.onTap,
      this.arrow = true,
      this.color = kDark,
      this.fg = Colors.white});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: fg,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (arrow) ...[
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward, size: 18)
            ],
          ]),
        ),
      );
}

/// Single-select pill row (PG / Hostel / Flat, Any / Boys / Girls ...)
class PillSelect extends StatefulWidget {
  final List<String> options;
  final int initial;
  final ValueChanged<int>? onChanged;
  const PillSelect(this.options, {super.key, this.initial = 0, this.onChanged});
  @override
  State<PillSelect> createState() => _PillSelectState();
}

class _PillSelectState extends State<PillSelect> {
  late int sel = widget.initial;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (int i = 0; i < widget.options.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => sel = i);
                  widget.onChanged?.call(i);
                },
                child: Container(
                  margin: EdgeInsets.only(
                      right: i == widget.options.length - 1 ? 0 : 10),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: sel == i ? kDark : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: sel == i ? kDark : const Color(0xFFE4E9EC)),
                  ),
                  child: Text(widget.options[i],
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: sel == i ? Colors.white : kInk)),
                ),
              ),
            ),
        ],
      );
}

class Logo extends StatelessWidget {
  final double size;
  final Color color;
  const Logo({super.key, this.size = 56, this.color = kMint});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Image.asset(
          'assets/images/1nestep_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
}

Widget sectionTitle(String t, {String? action}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(t,
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: kInk)),
        if (action != null)
          Text(action,
              style: const TextStyle(
                  fontSize: 12, color: kTeal, fontWeight: FontWeight.w600)),
      ],
    );
