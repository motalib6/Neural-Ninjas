import 'package:flutter/material.dart';

/// M3 styled mandi price card
/// Shows market name, modal price, and trend
class AgriPriceCard extends StatelessWidget {
  final String marketName;
  final double price;
  final String crop;
  final double? mspPrice;
  final double? changePercent;
  final String source;
  final VoidCallback? onTap;

  const AgriPriceCard({
    super.key,
    required this.marketName,
    required this.price,
    required this.crop,
    this.mspPrice,
    this.changePercent,
    this.source = 'data.gov.in',
    this.onTap,
  });

  bool get _aboveMSP => mspPrice != null && price >= mspPrice!;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Leading icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text('🌾', style: TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 14),

              // Market details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      marketName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      crop,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Price + trend
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹${price.round()}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (changePercent != null) ...[
                        Icon(
                          changePercent! >= 0
                              ? Icons.trending_up
                              : Icons.trending_down,
                          size: 16,
                          color: changePercent! >= 0
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFFC62828),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${changePercent! >= 0 ? '+' : ''}${changePercent!.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: changePercent! >= 0
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFC62828),
                          ),
                        ),
                      ],
                      if (mspPrice != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _aboveMSP
                                ? const Color(0xFF2E7D32).withOpacity(0.1)
                                : const Color(0xFFC62828).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _aboveMSP ? '> MSP' : '< MSP',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _aboveMSP
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFFC62828),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),

              // Chevron
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                color: scheme.onSurfaceVariant.withOpacity(0.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
