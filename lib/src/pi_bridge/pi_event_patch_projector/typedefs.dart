// The projector's injectable seams: a cancellable frame handle, a frame
// scheduler, and a cost estimator (issue #213, ZAG-005).
part of '../pi_event_patch_projector.dart';

/// Cancels a scheduled frame that has not run yet.
typedef PiProjectorCancel = void Function();

/// Schedules one coalesced frame: [onFrame] runs [delay] after the call.
///
/// Returns a [PiProjectorCancel] so a frame the projector no longer needs (a
/// direct [PiEventPatchProjector.flush] or a dispose) is dropped instead of
/// firing later against a disposed projector. Injectable so a test can hold a
/// frame and observe the burst before it is written; the default is a
/// [Timer].
typedef PiProjectorScheduler = PiProjectorCancel Function(
  Duration delay,
  void Function() onFrame,
);

/// Estimates the USD cost of one pi [Usage].
///
/// pi's [Usage] carries token counts only, so USD is a host concern: the
/// projector commits whatever this estimator answers (zero by default).
typedef PiCostEstimator = double Function(Usage usage);
