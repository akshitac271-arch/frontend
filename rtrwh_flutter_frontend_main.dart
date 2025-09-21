import 'package:flutter/material.dart';

void main() => runApp(RTRWHApp());

class RTRWHApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RTRWH & Artificial Recharge Estimator',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _formKey = GlobalKey<FormState>();

  // Inputs
  String location = '';
  double roofArea = 50.0; // m2
  double avgRainfall = 600.0; // mm/year (user may supply annual or monthly toggle)
  double runoffCoeff = 0.85; // dimensionless
  double availableSpace = 10.0; // m2 - for tanks/pits
  bool rainfallIsAnnual = true; // toggle: annual or monthly
  double costPerCubicMeter = 5000.0; // INR per m3 storage - default estimate

  // Results
  double harvestedLitersPerYear = 0.0;
  double harvestedCubicMeterPerYear = 0.0;
  double recommendedTankLiters = 0.0;
  double recommendedRechargeVolumeLiters = 0.0;
  String recommendedStructure = '';
  double estimatedCostINR = 0.0;

  void calculate() {
    // --- Step 1: interpret rainfall ---
    // If user gave monthly rainfall (mm/month), convert to annual by *12
    double annualRainfall = rainfallIsAnnual ? avgRainfall : avgRainfall * 12.0;

    // --- Step 2: harvested volume calculation ---
    // Formula: liters = roof_area(m2) * rainfall(mm) * runoff_coeff
    // Explanation: 1 mm rainfall on 1 m2 = 1 liter
    // So harvestedLiters = roofArea * annualRainfall * runoffCoeff
    double harvestedLiters = roofArea * annualRainfall * runoffCoeff;

    // Convert to cubic meters
    double harvestedM3 = harvestedLiters / 1000.0;

    // --- Step 3: recommended storage / recharge sizing heuristics ---
    // Common sizing approaches:
    // - For storage tank: size to capture between 10% and 30% of annual yield depending on user needs.
    //   We'll propose 20% of annual harvested volume as a baseline storage recommendation.
    // - For artificial recharge (percolation pit): recommend a pit volume able to take a design storm
    //   We'll compute an event harvest for a design storm of 30 mm (adjustable) and recommend
    //   recharge pit sized to accept that event.

    double tankFraction = 0.20; // 20% of annual harvest
    double tankLiters = harvestedLiters * tankFraction;

    double designStorm_mm = 30.0; // mm
    double eventHarvestLiters = roofArea * designStorm_mm * runoffCoeff;

    // For recharge pit recommendation, assume we want to infiltrate the design storm volume.
    double rechargeLiters = eventHarvestLiters;

    // Simple space check: if availableSpace is small, tank footprint limits tank height. Assume
    // a practical max tank height of 2.5 m. So max volume from footprint = availableSpace * 2.5 m * 1000 L/m3
    double maxTankFromFootprintLiters = availableSpace * 2.5 * 1000.0;

    // Final recommended tank liters is min(tankLiters, maxTankFromFootprintLiters).
    double finalTankLiters = tankLiters;
    if (maxTankFromFootprintLiters < tankLiters) {
      finalTankLiters = maxTankFromFootprintLiters;
    }

    // Cost estimate for storage (if chosen) using costPerCubicMeter
    double estimatedCost = (finalTankLiters / 1000.0) * costPerCubicMeter;

    // Simple logic to recommend structure type
    String structure;
    if (availableSpace < 4.0) {
      structure = 'Small footprint: Recommend above-ground or underground tanks (prefab)';
    } else if (availableSpace >= 4.0 && availableSpace <= 20.0) {
      structure = 'Recommend a combination: storage tanks + small recharge pit / soakaway';
    } else {
      structure = 'Recommend recharge pits / percolation trenches with overflow to storage tank';
    }

    setState(() {
      harvestedLitersPerYear = harvestedLiters;
      harvestedCubicMeterPerYear = harvestedM3;
      recommendedTankLiters = finalTankLiters;
      recommendedRechargeVolumeLiters = rechargeLiters;
      recommendedStructure = structure;
      estimatedCostINR = estimatedCost;
    });
  }

  Widget _numberField({
    required String label,
    required String suffix,
    required double initialValue,
    required ValueChanged<double> onChanged,
  }) {
    final controller = TextEditingController(text: initialValue.toString());
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, suffixText: suffix, border: OutlineInputBorder()),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return 'Required';
        final v = double.tryParse(value.replaceAll(',', ''));
        if (v == null) return 'Enter a number';
        if (v < 0) return 'Must be >= 0';
        return null;
      },
      onChanged: (val) {
        final v = double.tryParse(val.replaceAll(',', ''));
        if (v != null) onChanged(v);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('RTRWH & AR On-spot Estimator'),
        actions: [
          IconButton(
              onPressed: () {
                showAboutDialog(
                  context: context,
                  applicationName: 'RTRWH Estimator',
                  applicationVersion: '1.0',
                  children: [
                    Text('Frontend demo for rooftop rainwater harvesting and artificial recharge sizing.'),
                  ],
                );
              },
              icon: Icon(Icons.info_outline))
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Enter site details', style: Theme.of(context).textTheme.headline6),
              SizedBox(height: 12),

              // Location
              TextFormField(
                initialValue: location,
                decoration: InputDecoration(labelText: 'Location (optional)', border: OutlineInputBorder()),
                onChanged: (v) => location = v,
              ),
              SizedBox(height: 12),

              // Roof area
              _numberField(
                label: 'Roof area (m²)',
                suffix: 'm²',
                initialValue: roofArea,
                onChanged: (v) => roofArea = v,
              ),
              SizedBox(height: 12),

              // Rainfall and toggle
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      label: rainfallIsAnnual ? 'Average rainfall (mm/year)' : 'Average rainfall (mm/month)',
                      suffix: 'mm',
                      initialValue: avgRainfall,
                      onChanged: (v) => avgRainfall = v,
                    ),
                  ),
                  SizedBox(width: 8),
                  Column(
                    children: [
                      Text('Type'),
                      Switch(
                        value: rainfallIsAnnual,
                        onChanged: (v) {
                          setState(() {
                            rainfallIsAnnual = v;
                          });
                        },
                        activeColor: Theme.of(context).primaryColor,
                      ),
                      Text(rainfallIsAnnual ? 'Annual' : 'Monthly')
                    ],
                  )
                ],
              ),

              SizedBox(height: 12),

              // Runoff coeff
              _numberField(
                label: 'Runoff coefficient (0 - 1)',
                suffix: '',
                initialValue: runoffCoeff,
                onChanged: (v) => runoffCoeff = v.clamp(0.0, 1.0),
              ),

              SizedBox(height: 12),

              // Available space
              _numberField(
                label: 'Available space for storage / pit (m²)',
                suffix: 'm²',
                initialValue: availableSpace,
                onChanged: (v) => availableSpace = v,
              ),

              SizedBox(height: 12),

              // Cost per m3
              _numberField(
                label: 'Estimated cost per m³ of storage (INR)',
                suffix: 'INR/m³',
                initialValue: costPerCubicMeter,
                onChanged: (v) => costPerCubicMeter = v,
              ),

              SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed: () {
                  if (_formKey.currentState?.validate() ?? false) {
                    calculate();
                    // Scroll to results by focusing
                    FocusScope.of(context).unfocus();
                  }
                },
                icon: Icon(Icons.calculate),
                label: Text('Calculate'),
              ),

              SizedBox(height: 20),

              // Results card
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Results', style: Theme.of(context).textTheme.subtitle1),
                      SizedBox(height: 12),

                      _resultRow('Estimated annual harvest',
                          '${harvestedLitersPerYear.toStringAsFixed(0)} L / ${harvestedCubicMeterPerYear.toStringAsFixed(2)} m³'),

                      SizedBox(height: 8),

                      _resultRow('Recommended storage tank (baseline 20% of annual)',
                          '${recommendedTankLiters.toStringAsFixed(0)} L (${(recommendedTankLiters / 1000.0).toStringAsFixed(2)} m³)'),

                      SizedBox(height: 8),

                      _resultRow('Recommended recharge volume (design storm 30 mm)',
                          '${recommendedRechargeVolumeLiters.toStringAsFixed(0)} L'),

                      SizedBox(height: 8),

                      _resultRow('Recommended structure', recommendedStructure),

                      SizedBox(height: 8),

                      _resultRow('Estimated cost for storage (approx.)', '₹ ${estimatedCostINR.toStringAsFixed(0)}'),

                      SizedBox(height: 12),

                      Text(
                        'Notes:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '- This is a frontend estimator for quick on-site sizing. For construction, consult a local civil engineer.',
                        style: TextStyle(fontSize: 12),
                      ),
                      Text(
                        '- To get local rainfall and groundwater data, connect to a backend or public APIs (e.g., meteorological department).',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 20),

              // Action suggestions
              Text('What next?', style: Theme.of(context).textTheme.subtitle1),
              SizedBox(height: 8),
              Text('- Use results to prepare a simple feasibility report.'),
              Text('- If you have a backend, send the inputs and save the site record for later.'),
              Text('- Add a map picker (package: google_maps_flutter) to capture site coordinates.'),

              SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(title)),
        SizedBox(width: 12),
        Text(value, style: TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
