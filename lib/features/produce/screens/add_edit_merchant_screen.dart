import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Form screen to add or edit a Produce Merchant.
class AddEditMerchantScreen extends ConsumerStatefulWidget {
  final String? merchantId;

  const AddEditMerchantScreen({super.key, this.merchantId});

  @override
  ConsumerState<AddEditMerchantScreen> createState() =>
      _AddEditMerchantScreenState();
}

class _AddEditMerchantScreenState extends ConsumerState<AddEditMerchantScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isLoading = false;
  ProduceMerchant? _existingMerchant;

  @override
  void initState() {
    super.initState();
    if (widget.merchantId != null) {
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _isLoading = true);
    final dao = ref.read(produceDaoProvider);
    final m = await dao.getMerchantById(widget.merchantId!);
    if (mounted && m != null) {
      setState(() {
        _existingMerchant = m;
        _nameController.text = m.name;
        _notesController.text = m.notes ?? '';
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final notes = _notesController.text.trim();
    final householdId = ref.read(activeHouseholdIdProvider);
    final dao = ref.read(produceDaoProvider);

    setState(() => _isLoading = true);

    try {
      final now = DateTime.now().toUtc();
      if (_existingMerchant != null) {
        final updated = _existingMerchant!.copyWith(
          name: name,
          notes: notes.isEmpty ? null : notes,
          updatedAt: now,
        );
        await dao.updateMerchant(updated);
      } else {
        const uuid = Uuid();
        final merchantId = uuid.v4();
        final newMerchant = ProduceMerchant(
          id: merchantId,
          householdId: householdId,
          name: name,
          notes: notes.isEmpty ? null : notes,
          createdAt: now,
          clientId: uuid.v4(),
        );
        await dao.insertMerchant(newMerchant);
      }

      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving merchant: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.merchantId != null;

    if (_isLoading && _existingMerchant == null && isEditing) {
      return const Scaffold(body: LoadingView());
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? l10n.editMerchant : l10n.addMerchant),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.merchantName,
                prefixIcon: const Icon(Icons.storefront_outlined),
                border: const OutlineInputBorder(),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n.merchantNameRequired;
                }
                return null;
              },
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              decoration: InputDecoration(
                labelText: l10n.notes,
                prefixIcon: const Icon(Icons.note_outlined),
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isLoading ? null : _save,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
