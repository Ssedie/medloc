import 'package:flutter/material.dart';
import '../models/facility.dart';

class FacilityFormDialog extends StatefulWidget {
  final Facility? facility;
  final Function(Facility) onSubmit;

  const FacilityFormDialog({
    super.key,
    this.facility,
    required this.onSubmit,
  });

  @override
  State<FacilityFormDialog> createState() => _FacilityFormDialogState();
}

class _FacilityFormDialogState extends State<FacilityFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _servicesController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  String _selectedType = 'Hospital';
  final List<String> _facilityTypes = ['Hospital', 'Clinic', 'Pharmacy'];

  @override
  void initState() {
    super.initState();
    // If editing, pre-fill the fields
    if (widget.facility != null) {
      _nameController.text = widget.facility!.name;
      _addressController.text = widget.facility!.address;
      _phoneController.text = widget.facility!.phone;
      _servicesController.text = widget.facility!.services;
      _latController.text = widget.facility!.latitude.toString();
      _lngController.text = widget.facility!.longitude.toString();
      _selectedType = widget.facility!.type;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _servicesController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      widget.onSubmit(
        Facility(
          id: widget.facility?.id,
          name: _nameController.text.trim(),
          type: _selectedType,
          address: _addressController.text.trim(),
          phone: _phoneController.text.trim(),
          services: _servicesController.text.trim(),
          latitude: double.parse(_latController.text),
          longitude: double.parse(_lngController.text),
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.local_hospital,
            color: Colors.green.shade700,
          ),
          const SizedBox(width: 8),
          Text(widget.facility == null ? 'Add Facility' : 'Edit Facility'),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Facility Name
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Facility Name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.local_hospital),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter facility name'
                    : null,
              ),
              const SizedBox(height: 12),

              // Facility Type Dropdown
              DropdownButtonFormField<String>(
                initialValue: _selectedType,
                decoration: const InputDecoration(
                  labelText: 'Facility Type',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category),
                ),
                items: _facilityTypes.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Row(
                      children: [
                        Icon(
                          _typeIcon(type),
                          color: _typeColor(type),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(type),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedType = value!;
                  });
                },
              ),
              const SizedBox(height: 12),

              // Address
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter address'
                    : null,
              ),
              const SizedBox(height: 12),

              // Phone
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter phone number'
                    : null,
              ),
              const SizedBox(height: 12),

              // Services
              TextFormField(
                controller: _servicesController,
                decoration: const InputDecoration(
                  labelText: 'Services (e.g. Emergency, Pediatrics)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.medical_services),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter services offered'
                    : null,
              ),
              const SizedBox(height: 12),

              // Latitude
              TextFormField(
                controller: _latController,
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.my_location),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Enter latitude';
                  if (double.tryParse(value) == null) return 'Invalid number';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Longitude
              TextFormField(
                controller: _lngController,
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.my_location),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Enter longitude';
                  if (double.tryParse(value) == null) return 'Invalid number';
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
          ),
          child: Text(widget.facility == null ? 'Add' : 'Update'),
        ),
      ],
    );
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'Hospital':
        return Icons.local_hospital;
      case 'Clinic':
        return Icons.medical_services;
      case 'Pharmacy':
        return Icons.local_pharmacy;
      default:
        return Icons.local_hospital;
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'Hospital':
        return Colors.red;
      case 'Clinic':
        return Colors.blue;
      case 'Pharmacy':
        return Colors.green;
      default:
        return Colors.red;
    }
  }
}