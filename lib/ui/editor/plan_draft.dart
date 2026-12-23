import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/training_plan.dart';
import 'undo_messenger.dart';

/// Plan w kreatorze, wspólny dla ekranu planu i ekranu bloku.
class PlanDraft extends ValueNotifier<TrainingPlan> {
  PlanDraft(super.plan, {required this.repository, required this.otherPlans});

  final EditablePlanRepository repository;

  /// Pozostałe plany, z których można brać ćwiczenia i rozgrzewki.
  final List<TrainingPlan> otherPlans;
}

/// Ekran kreatora, który zapisuje plan po każdej zmianie, a usunięcie pozwala
/// cofnąć.
mixin PlanDraftEditing<T extends StatefulWidget> on State<T>, UndoMessenger<T> {
  PlanDraft get draft;

  TrainingPlan get plan => draft.value;

  void updatePlan(TrainingPlan plan) {
    hideMessage();
    draft.value = plan;
    if (mounted) setState(() {});
    _save();
  }

  Future<void> _save() async {
    try {
      await draft.repository.save(plan);
    } on AppException catch (error) {
      if (!mounted) return;
      showMessage(error.message, action: tr('Ponów', 'Retry'), onAction: _save);
    }
  }

  /// Zapisuje plan po usunięciu [name] i pozwala to cofnąć.
  void updateAfterRemoval(TrainingPlan left, String name) {
    final before = plan;
    updatePlan(left);
    showMessage(
      tr('Usunięto: $name', 'Deleted: $name'),
      action: tr('Cofnij', 'Undo'),
      onAction: () => updatePlan(before),
    );
  }
}
